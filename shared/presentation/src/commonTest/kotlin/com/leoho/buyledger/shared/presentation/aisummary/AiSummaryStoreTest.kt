@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.aisummary

import com.leoho.buyledger.shared.capabilities.AiCredentialResolver
import com.leoho.buyledger.shared.capabilities.AiSummaryEmitter
import com.leoho.buyledger.shared.capabilities.AiSummaryGenerator
import com.leoho.buyledger.shared.capabilities.AiSummaryRequest
import com.leoho.buyledger.shared.capabilities.AiSummaryResult
import com.leoho.buyledger.shared.capabilities.BuiltInCredentialReader
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.capabilities.SecretText
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.RecordingFaultReporter
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreTester
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.testStore
import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Duration.Companion.seconds
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.delay
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.runTest

/** 測試 AI 摘要畫面的 Store：串流、完成、截斷、失敗、重試與關閉 */
class AiSummaryStoreTest {

    /** 假的金鑰原文，不可出現在任何印出的內容 */
    private val plainKey = "sk-fake-secret-123"

    /** 假的摘要指令，不可出現在任何印出的內容 */
    private val prompt = "fake-prompt-456"

    /** 被讀取過的金鑰名稱 */
    private val requestedKeyNames = mutableListOf<String>()

    /** 讀取內建金鑰的結果；`null` 代表沒有設定 */
    private var readKey: () -> SecretText? = { SecretText(plainKey) }

    /** 以 [readKey] 讀取金鑰 */
    private val credentials = AiCredentialResolver(
        object : BuiltInCredentialReader {
            override fun read(name: String): SecretText? {
                requestedKeyNames += name
                return readKey()
            }
        },
    )

    /** 由測試決定內容的產生器；每個測試各有一個 */
    private val generator = FakeAiSummaryGenerator()

    // spectra-scenario: ai-order-summary / Streaming renders incrementally
    // spectra-scenario: ai-order-summary / Stream completion
    /** 驗證收到的文字依序累加，產生器結束後標記完成而且沒有截斷 */
    @Test
    fun send_開始後收到多段文字_依序累加並標記完成() = testSummary {
        // Given
        generator.script = { emitter ->
            emitter.emit("# 標題\n")
            emitter.emit("- 項目 A\n")
            emitter.emit("- 項目 B")
            AiSummaryResult.Completed
        }

        // When
        send(Started)

        // Then
        receive(SummaryTextReceived("# 標題\n")) { copy(summaryText = "# 標題\n") }
        receive(SummaryTextReceived("- 項目 A\n")) { copy(summaryText = "# 標題\n- 項目 A\n") }
        receive(SummaryTextReceived("- 項目 B")) { copy(summaryText = "# 標題\n- 項目 A\n- 項目 B") }
        receive(SummaryFinished(isTruncated = false)) { copy(phase = AiSummaryPhase.Finished(isTruncated = false)) }
    }

    // spectra-scenario: ai-order-summary / The summary sheet passes the configured provider and model
    /** 驗證以建立時的供應商讀取金鑰，並把指令、供應商與模型原樣放進請求 */
    @Test
    fun send_開始_以供應商的金鑰送出一次請求() = testSummary {
        // Given
        generator.script = { emitter ->
            emitter.emit("內容")
            AiSummaryResult.Completed
        }

        // When
        send(Started)
        receiveText("內容")
        receive(SummaryFinished(isTruncated = false)) { copy(phase = AiSummaryPhase.Finished(isTruncated = false)) }

        // Then
        val expected = AiSummaryRequest(
            prompt = prompt,
            providerId = "anthropic",
            model = "claude-sonnet-5-5",
            apiKey = SecretText(plainKey),
        )
        assertEquals(listOf("ANTHROPIC_API_KEY"), requestedKeyNames)
        assertEquals(listOf(expected), generator.requests)
    }

    // spectra-scenario: ai-order-summary / Missing API key
    /** 驗證沒有設定金鑰時顯示未設定，而且不送出請求 */
    @Test
    fun send_沒有設定金鑰_顯示未設定而且不送出請求() = testSummary {
        // Given
        readKey = { null }

        // When
        send(Started)

        // Then
        receiveFailure(AiSummaryFailure.NotConfigured, code = "NotConfigured")
        assertEquals(emptyList(), generator.requests)
    }

    /** 驗證讀取金鑰丟出例外時顯示無法分類的失敗，紀錄只有例外的類別名稱，也不送出請求 */
    @Test
    fun send_讀取金鑰丟出例外_回報錯誤並顯示無法分類的失敗() = testSummary {
        // Given
        readKey = { error("$plainKey $prompt") }

        // When
        send(Started)

        // Then
        receive(SummaryFailed(AiSummaryFailure.Unknown)) {
            copy(phase = AiSummaryPhase.Failed(AiSummaryFailure.Unknown))
        }
        expectFault(
            StoreFaultKind.EFFECT_FAILED,
            detail = "RecordingReducer：STREAM_SUMMARY，IllegalStateException",
        )
        assertEquals(emptyList(), generator.requests)
    }

    // spectra-scenario: ai-order-summary / Service or transport error
    /** 驗證產生器回報的每種失敗都原樣成為失敗的原因，紀錄只有種類、沒有代碼 */
    @Test
    fun send_產生器回報各種失敗_顯示對應的原因() {
        val codes = listOf<Pair<NetworkFailure, String>>(
            NetworkFailure.InvalidKey to "InvalidKey",
            NetworkFailure.QuotaExceeded to "QuotaExceeded",
            NetworkFailure.Http(statusCode = 429) to "Http",
            NetworkFailure.Http(statusCode = 529) to "Http",
            NetworkFailure.Transport to "Transport",
            NetworkFailure.Decoding to "Decoding",
            NetworkFailure.Api(code = "invalid_request") to "Api",
            NetworkFailure.Api(code = "refused") to "Api",
        )
        for ((failure, code) in codes) {
            testSummary {
                // Given
                generator.script = { AiSummaryResult.Failed(failure) }

                // When
                send(Started)

                // Then
                receiveFailure(AiSummaryFailure.Service(failure), code)
            }
        }
    }

    // spectra-scenario: ai-order-summary / Service or transport error
    /** 驗證收到部分文字後連線失敗時，文字留在狀態裡，進度是失敗而不是完成 */
    @Test
    fun send_收到部分文字後連線失敗_保留文字並顯示失敗() = testSummary {
        // Given
        generator.script = { emitter ->
            emitter.emit("部分內容")
            AiSummaryResult.Failed(NetworkFailure.Transport)
        }

        // When
        send(Started)

        // Then
        receiveText("部分內容")
        receiveFailure(AiSummaryFailure.Service(NetworkFailure.Transport), code = "Transport")
    }

    /** 驗證產生器回報無法分類的失敗或丟出例外時，都顯示無法分類的失敗 */
    @Test
    fun send_產生器丟出例外或回報未知失敗_顯示無法分類的失敗() {
        val scripts = listOf<suspend (AiSummaryEmitter) -> AiSummaryResult>(
            { AiSummaryResult.UnknownFailure },
            { error("產生失敗") },
        )
        for (script in scripts) {
            testSummary {
                // Given
                generator.script = script

                // When
                send(Started)

                // Then
                receiveFailure(AiSummaryFailure.Unknown, code = "Unknown")
            }
        }
    }

    // spectra-scenario: ai-order-summary / A stream that ends without content shows a failure
    /** 驗證沒有收到任何文字就結束時顯示失敗，不當成完成 */
    @Test
    fun send_沒有任何文字就結束_顯示失敗() = testSummary {
        // Given
        generator.script = { AiSummaryResult.Completed }

        // When
        send(Started)

        // Then
        receiveFailure(AiSummaryFailure.EmptySummary, code = "EmptySummary")
    }

    // spectra-scenario: ai-order-summary / A stream that ends without content shows a failure
    /** 驗證只收到空白就結束時顯示失敗，收到的空白留在狀態裡 */
    @Test
    fun send_只有空白就結束_顯示失敗並保留空白() = testSummary {
        // Given
        generator.script = { emitter ->
            emitter.emit("\n  ")
            AiSummaryResult.Completed
        }

        // When
        send(Started)

        // Then
        receiveText("\n  ")
        receiveFailure(AiSummaryFailure.EmptySummary, code = "EmptySummary")
    }

    // spectra-scenario: ai-order-summary / Overall 30-second duration limit ends a slow stream
    // spectra-scenario: shared-presentation-store / An AI summary times out with partial text
    /** 驗證持續收到文字但超過 30 秒時取消產生器，保留收到的文字並標記截斷 */
    @Test
    fun send_超過30秒仍在產生_保留文字並標記截斷() = testSummary {
        // Given
        generator.script = { emitter ->
            repeat(10) { index ->
                emitter.emit("第 $index 段\n")
                delay(7.seconds)
            }
            AiSummaryResult.Completed
        }
        send(Started)
        testScope.testScheduler.advanceTimeBy(30.seconds - 1.milliseconds)
        testScope.testScheduler.runCurrent()
        val cancellationsBeforeLimit = generator.cancellationCount

        // When
        testScope.testScheduler.advanceTimeBy(1.milliseconds)
        testScope.testScheduler.runCurrent()

        // Then
        repeat(5) { index -> receiveText("第 $index 段\n") }
        receive(SummaryFinished(isTruncated = true)) { copy(phase = AiSummaryPhase.Finished(isTruncated = true)) }
        assertEquals(0, cancellationsBeforeLimit)
        assertEquals(1, generator.cancellationCount)
    }

    // spectra-scenario: ai-order-summary / A stream that ends without content shows a failure
    /** 驗證 30 秒內沒有收到文字或只有空白時取消產生器並顯示失敗，不是截斷 */
    @Test
    fun send_超過30秒沒有內容_顯示失敗而不是截斷() {
        for (texts in listOf(emptyList<String>(), listOf("\n  "))) {
            testSummary {
                // Given
                generator.script = { emitter ->
                    texts.forEach(emitter::emit)
                    awaitCancellation()
                }
                send(Started)
                texts.forEach { receiveText(it) }

                // When
                testScope.testScheduler.runCurrent()
                testScope.testScheduler.advanceTimeBy(30.seconds)

                // Then
                receiveFailure(AiSummaryFailure.EmptySummary, code = "EmptySummary")
            }
        }
        assertEquals(2, generator.cancellationCount)
    }

    /** 驗證失敗後重試會清除內容、重新產生，成功後標記完成 */
    @Test
    fun send_失敗後重試_清除內容並重新產生() = testSummary {
        // Given
        val results = ArrayDeque(
            listOf<AiSummaryResult>(AiSummaryResult.Failed(NetworkFailure.Transport), AiSummaryResult.Completed),
        )
        generator.script = { emitter ->
            emitter.emit("內容")
            results.removeFirst()
        }
        send(Started)
        receiveText("內容")
        receiveFailure(AiSummaryFailure.Service(NetworkFailure.Transport), code = "Transport")

        // When
        send(AiSummaryIntent.RetryRequested) { AiSummaryState(summaryText = "", phase = AiSummaryPhase.Streaming) }

        // Then
        receiveText("內容")
        receive(SummaryFinished(isTruncated = false)) { copy(phase = AiSummaryPhase.Finished(isTruncated = false)) }
        assertEquals(2, generator.requests.size)
    }

    /** 驗證重試時重新讀取金鑰，補上設定後可以產生摘要 */
    @Test
    fun send_補上金鑰後重試_重新讀取金鑰並完成() = testSummary {
        // Given
        generator.script = { emitter ->
            emitter.emit("內容")
            AiSummaryResult.Completed
        }
        readKey = { null }
        send(Started)
        receiveFailure(AiSummaryFailure.NotConfigured, code = "NotConfigured")

        // When
        readKey = { SecretText(plainKey) }
        send(AiSummaryIntent.RetryRequested) { copy(phase = AiSummaryPhase.Streaming) }

        // Then
        receiveText("內容")
        receive(SummaryFinished(isTruncated = false)) { copy(phase = AiSummaryPhase.Finished(isTruncated = false)) }
    }

    // spectra-scenario: shared-presentation-store / Restarting a keyed effect
    /** 驗證產生中重試會取消上一次，之後只收到新的文字 */
    @Test
    fun send_產生中重試_取消上一次而且只收到新的文字() =
        testSummary(runningEffects = setOf(AiSummaryEffectKey.STREAM_SUMMARY)) {
            // Given
            generator.script = { emitter ->
                val text = "第 ${generator.requests.size} 次"
                emitter.emit(text)
                try {
                    awaitCancellation()
                } finally {
                    emitter.emit("$text 取消後")
                }
            }
            send(Started)
            receiveText("第 1 次")

            // When
            send(AiSummaryIntent.RetryRequested) { copy(summaryText = "") }

            // Then
            receiveText("第 2 次")
            assertEquals(1, generator.cancellationCount)
        }

    // spectra-scenario: ai-order-summary / Cancel by dismissing the sheet
    // spectra-scenario: shared-presentation-store / Cancelling an AI summary
    /** 驗證產生中點選關閉時取消產生器並要求關閉一次，進度不變成失敗 */
    @Test
    fun send_產生中點選關閉_取消產生並要求關閉() = testSummary {
        // Given
        generator.script = { emitter ->
            emitter.emit("部分內容")
            try {
                awaitCancellation()
            } finally {
                emitter.emit("取消後")
            }
        }
        send(Started)
        receiveText("部分內容")

        // When
        send(AiSummaryIntent.CloseTapped)
        testScope.testScheduler.runCurrent()

        // Then
        expectOutputs(AiSummaryOutput.CloseRequested)
        assertEquals(1, generator.cancellationCount)
    }

    /** 驗證失敗後點選關閉也會要求關閉 */
    @Test
    fun send_失敗後點選關閉_要求關閉() = testSummary {
        // Given
        generator.script = { AiSummaryResult.UnknownFailure }
        send(Started)
        receiveFailure(AiSummaryFailure.Unknown, code = "Unknown")

        // When
        send(AiSummaryIntent.CloseTapped)

        // Then
        expectOutputs(AiSummaryOutput.CloseRequested)
    }

    // spectra-scenario: shared-presentation-store / Cancelling an AI summary
    /** 驗證建立 Store 後不必送意圖就開始產生；產生中直接關閉 Store 時取消產生器，之後的文字與錯誤都沒有 */
    @Test
    fun makeAiSummaryStore_建立後直接關閉_立刻開始產生而且關閉時取消() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式與關閉之後的狀態
        // Given
        val reporter = RecordingFaultReporter()
        generator.script = { emitter ->
            emitter.emit("部分內容")
            try {
                awaitCancellation()
            } finally {
                emitter.emit("取消後")
            }
        }
        val store = makeAiSummaryStore(
            runtime = makeTestRuntime(reporter),
            generator = generator,
            credentials = credentials,
            prompt = prompt,
            providerId = "anthropic",
            model = "claude-sonnet-5-5",
        )
        testScheduler.runCurrent()
        val stateWhileOpen = store.state.value

        // When
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(AiSummaryState(summaryText = "部分內容", phase = AiSummaryPhase.Streaming), stateWhileOpen)
        assertEquals(stateWhileOpen, store.state.value)
        assertEquals(1, generator.requests.size)
        assertEquals(1, generator.cancellationCount)
        assertEquals(emptyList(), reporter.faults.toList())
    }

    /** 驗證不論完成、失敗、丟出例外或逾時，狀態、意圖、輸出與錯誤紀錄印出來都沒有金鑰與摘要指令 */
    @Test
    fun reduce_各種結束方式_印出的內容沒有金鑰與指令() {
        val scripts = listOf<suspend (AiSummaryEmitter) -> AiSummaryResult>(
            { emitter ->
                emitter.emit("內容")
                AiSummaryResult.Completed
            },
            { AiSummaryResult.Failed(NetworkFailure.InvalidKey) },
            { error("$plainKey $prompt") },
            { awaitCancellation() },
        )
        for (script in scripts) {
            runTest {
                // 不用 `StoreTester`：要檢查的是每一步印出來的文字
                // Given
                generator.script = script
                val reporter = RecordingFaultReporter()
                val reducer = PrintingReducer(makeReducer())
                val store = Store(reducer, makeTestRuntime(reporter))

                // When
                store.send(Started)
                testScheduler.runCurrent()
                testScheduler.advanceTimeBy(30.seconds)
                testScheduler.runCurrent()
                store.send(AiSummaryIntent.CloseTapped)

                // Then
                val printed = reducer.printed + reporter.faults.map { "$it" } + "${store.takeOutputs()}"
                assertFalse(store.state.value.phase is AiSummaryPhase.Streaming, "摘要還沒有結束")
                for (text in printed) {
                    assertFalse(plainKey in text, "印出的內容含有金鑰")
                    assertFalse(prompt in text, "印出的內容含有摘要指令")
                }
                store.close()
            }
        }
        assertEquals(scripts.size, generator.requests.size)
    }

    /** 驗證測試失敗時，`StoreTester` 列出的內容沒有金鑰與摘要指令 */
    @Test
    fun testStore_沒有說明回報的失敗_訊息沒有金鑰與指令() {
        // Given
        generator.script = { AiSummaryResult.Failed(NetworkFailure.InvalidKey) }

        // When
        val failure = assertFailsWith<AssertionError> { testSummary { send(Started) } }

        // Then
        val message = failure.message.orEmpty()
        assertContains(message, "- 意圖 SummaryFailed")
        assertContains(message, "- 錯誤 LOAD_FAILED")
        assertFalse(plainKey in message, "失敗訊息含有金鑰")
        assertFalse(prompt in message, "失敗訊息含有摘要指令")
        assertEquals(1, generator.requests.size)
    }

    /**
     * 以窮舉的方式測試 AI 摘要的 reducer，產生器是 [generator]
     *
     * @param runningEffects 測試結束時預期還在執行的副作用
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testSummary(
        runningEffects: Set<EffectKey> = emptySet(),
        body: suspend StoreTester<AiSummaryState, AiSummaryIntent, AiSummaryOutput>.() -> Unit,
    ): TestResult = testStore(makeReducer = { makeReducer() }, runningEffects = runningEffects, body = body)

    /**
     * 建立受測的 reducer，供應商與模型固定
     *
     * @return 使用 [generator] 與 [credentials] 的 reducer
     */
    private fun makeReducer(): AiSummaryReducer = AiSummaryReducer(
        generator = generator,
        credentials = credentials,
        prompt = prompt,
        providerId = "anthropic",
        model = "claude-sonnet-5-5",
    )

    /**
     * 說明收到一段文字，它接在目前的摘要後面
     *
     * @param text 收到的文字
     */
    private fun StoreTester<AiSummaryState, AiSummaryIntent, AiSummaryOutput>.receiveText(text: String) {
        receive(SummaryTextReceived(text)) { copy(summaryText = summaryText + text) }
    }

    /**
     * 說明摘要失敗與它的紀錄，摘要文字不變
     *
     * @param reason 失敗的原因
     * @param code 紀錄裡的失敗種類
     */
    private fun StoreTester<AiSummaryState, AiSummaryIntent, AiSummaryOutput>.receiveFailure(
        reason: AiSummaryFailure,
        code: String,
    ) {
        receive(SummaryFailed(reason)) { copy(phase = AiSummaryPhase.Failed(reason)) }
        expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：STREAM_SUMMARY，$code")
    }

    /** 依 [script] 送出文字的產生器 */
    private class FakeAiSummaryGenerator : AiSummaryGenerator {

        /** 收到請求時執行的內容；預設沒有任何文字就完成 */
        var script: suspend (AiSummaryEmitter) -> AiSummaryResult = { AiSummaryResult.Completed }

        /** 依序收到的請求 */
        val requests = mutableListOf<AiSummaryRequest>()

        /** 產生途中被取消的次數 */
        var cancellationCount = 0
            private set

        /**
         * 記下請求並執行 [script]
         *
         * @param request 摘要請求
         * @param emitter 接收文字的物件
         * @return [script] 的結果
         * @throws CancellationException 被取消時
         */
        override suspend fun generate(request: AiSummaryRequest, emitter: AiSummaryEmitter): AiSummaryResult {
            requests += request
            try {
                return script(emitter)
            } catch (exception: CancellationException) {
                cancellationCount += 1
                throw exception
            }
        }

        /**
         * 固定可以產生
         *
         * @return `true`
         */
        override fun isAvailable(): Boolean = true
    }

    /**
     * 包在受測 reducer 外面，記下每一步印出來的文字
     *
     * @property base 受測的 reducer
     */
    private class PrintingReducer(
        private val base: AiSummaryReducer,
    ) : Reducer<AiSummaryState, AiSummaryIntent, AiSummaryOutput> {

        /** reducer、意圖、處理後的狀態與輸出印出來的文字 */
        val printed = mutableListOf("$base")

        /**
         * 受測 reducer 的初始狀態
         *
         * @return 初始狀態
         */
        override fun initialState(): AiSummaryState = base.initialState()

        /**
         * 交給受測的 reducer 處理，並記下印出來的文字
         *
         * @param state 目前的狀態
         * @param intent 要處理的意圖
         * @return 受測 reducer 的結果
         */
        override fun reduce(
            state: AiSummaryState,
            intent: AiSummaryIntent,
        ): Next<AiSummaryState, AiSummaryIntent, AiSummaryOutput> {
            val next = base.reduce(state, intent)
            printed += listOf("$intent", "${next.state}", "${next.outputs}")
            return next
        }
    }
}
