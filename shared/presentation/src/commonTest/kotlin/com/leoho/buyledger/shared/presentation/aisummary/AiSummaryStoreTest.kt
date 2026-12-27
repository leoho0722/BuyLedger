@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.aisummary

import com.leoho.buyledger.shared.capabilities.AiCredential
import com.leoho.buyledger.shared.capabilities.AiCredentialIssueResult
import com.leoho.buyledger.shared.capabilities.AiCredentialResolver
import com.leoho.buyledger.shared.capabilities.AiCredentialType
import com.leoho.buyledger.shared.capabilities.AiMenuModel
import com.leoho.buyledger.shared.capabilities.AiMenuProvider
import com.leoho.buyledger.shared.capabilities.AiModelMenuRepository
import com.leoho.buyledger.shared.capabilities.AiModelMenuResult
import com.leoho.buyledger.shared.capabilities.AiModelSelection
import com.leoho.buyledger.shared.capabilities.AiSummaryEmitter
import com.leoho.buyledger.shared.capabilities.AiSummaryGenerator
import com.leoho.buyledger.shared.capabilities.AiSummaryRequest
import com.leoho.buyledger.shared.capabilities.AiSummaryResult
import com.leoho.buyledger.shared.capabilities.BackendAiService
import com.leoho.buyledger.shared.capabilities.IssuedAiCredential
import com.leoho.buyledger.shared.capabilities.IssuedAiCredentialSource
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
import com.leoho.buyledger.shared.presentation.settings.FakePreferenceStorage
import com.leoho.buyledger.shared.presentation.settings.FakeSecureCredentialStorage
import com.leoho.buyledger.shared.presentation.testStore
import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.time.Clock
import kotlin.time.Duration.Companion.hours
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Duration.Companion.seconds
import kotlin.time.Instant
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.delay
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.currentTime
import kotlinx.coroutines.test.runTest

/** 測試 AI 摘要畫面的 Store：取得與更換憑證、模型選單、串流、完成、截斷、失敗、重試與關閉 */
class AiSummaryStoreTest {

    /** 每個假憑證共同的開頭，不可出現在任何印出的內容 */
    private val plainKey = "example-token-secret"

    /** 假的摘要指令，不可出現在任何印出的內容 */
    private val prompt = "fake-prompt-456"

    /** 由測試決定憑證與選單的後端，沒有另外指定時立刻提供；每個測試各有一個 */
    private val backend = FakeBackendAiService(
        menu = { makeMenu("claude-sonnet-5-6", "claude-haiku-5-5") },
        issue = { makeIssued(it) },
    )

    /** 保存模型選單的地方；每個測試各有一個 */
    private val storage = FakePreferenceStorage()

    /** 保存使用者自己的金鑰，預設沒有存過；每個測試各有一個 */
    private val ownKeys = FakeSecureCredentialStorage()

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
    // spectra-scenario: api-key-handling / A summary request carries the provider credential in a header
    /** 驗證以建立時的供應商取得憑證，並把指令、供應商、選擇的模型與憑證原樣放進請求 */
    @Test
    fun send_開始_以後端發放的憑證送出一次請求() = testSummary(chosenModel = "claude-haiku-5-5") {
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
            model = "claude-haiku-5-5",
            credential = makeCredential(1),
        )
        assertEquals(listOf("anthropic"), backend.requestedProviderIds)
        assertEquals(listOf(expected), generator.requests)
    }

    // spectra-scenario: ai-order-summary / The default configuration summarizes with Claude Sonnet 5.6
    /** 驗證沒有選過模型時使用選單的預設模型；從未收到選單時使用內建的預設模型並記錄原因 */
    @Test
    fun send_沒有選過模型_使用選單或內建的預設() {
        val cases = listOf(
            Triple(makeMenu("claude-sonnet-5-6", "claude-haiku-5-5"), "claude-sonnet-5-6", null),
            Triple(makeMenu("claude-haiku-5-5", "claude-sonnet-5-6"), "claude-haiku-5-5", null),
            Triple(AiModelMenuResult.Failed(NetworkFailure.Http(statusCode = 503)), "claude-sonnet-5-6", "Http"),
        )
        for ((menu, model, faultCode) in cases) {
            storage.values.clear()
            testSummary {
                // Given
                backend.menu = { menu }
                generator.script = { emitter ->
                    emitter.emit("內容")
                    AiSummaryResult.Completed
                }

                // When
                send(Started)

                // Then
                if (faultCode != null) expectMenuFault(faultCode)
                receiveCompleteSummary()
                assertEquals(model, generator.requests.last().model)
            }
        }
    }

    // spectra-scenario: ai-order-summary / The menu does not arrive while a summary is requested
    /** 驗證選單過期又等不到新的時，5 秒後以上次的選單決定模型，等待不計入時間上限；8 秒後才到的選單留給下一次 */
    @Test
    fun send_選單過期而且8秒後才收到_5秒後以上次的選單產生() = testSummary {
        // Given
        var requestedAt = 0L
        // 預設和內建的不同，才分得出用的是上次的選單
        backend.menu = { makeMenu("claude-haiku-5-5") }
        generator.script = { emitter ->
            requestedAt = testScope.currentTime
            delay(28.seconds)
            emitter.emit("內容")
            AiSummaryResult.Completed
        }
        send(Started)
        testScope.testScheduler.advanceTimeBy(29.seconds)
        receiveCompleteSummary()
        testScope.testScheduler.advanceTimeBy(48.hours)
        backend.menu = {
            delay(8.seconds)
            makeMenu("claude-opus-5-6")
        }
        val startedAt = testScope.currentTime

        // When
        send(AiSummaryIntent.RetryRequested) { copy(summaryText = "", phase = AiSummaryPhase.Streaming) }
        testScope.testScheduler.advanceTimeBy(34.seconds)

        // Then
        expectMenuFault("Transport")
        receiveCompleteSummary()
        assertEquals(5_000, requestedAt - startedAt)

        // When
        send(AiSummaryIntent.RetryRequested) { copy(summaryText = "", phase = AiSummaryPhase.Streaming) }
        testScope.testScheduler.advanceTimeBy(29.seconds)

        // Then
        receiveCompleteSummary()
        assertEquals(
            listOf("claude-haiku-5-5", "claude-haiku-5-5", "claude-opus-5-6"),
            generator.requests.map { it.model },
        )
        assertEquals(2, backend.menuRequestCount)
    }

    // spectra-scenario: ai-order-summary / The menu does not arrive while a summary is requested
    /** 驗證從未收到選單而且後端沒有回應時，5 秒後以選擇的模型送出，沒有選過時使用內建的預設模型 */
    @Test
    fun send_從未收到選單而且沒有回應_5秒後以選擇或內建的模型送出() {
        for ((chosenModel, model) in listOf("claude-haiku-5-5" to "claude-haiku-5-5", null to "claude-sonnet-5-6")) {
            testSummary(chosenModel) {
                // Given
                var requestedAt = 0L
                backend.menu = { awaitCancellation() }
                generator.script = { emitter ->
                    requestedAt = testScope.currentTime
                    emitter.emit("內容")
                    AiSummaryResult.Completed
                }

                // When
                send(Started)
                testScope.testScheduler.advanceTimeBy(6.seconds)

                // Then
                expectMenuFault("Transport")
                receiveCompleteSummary()
                assertEquals(5_000, requestedAt)
                assertEquals(model, generator.requests.last().model)
            }
        }
    }

    /** 驗證選單沒有回應而且憑證花 6 秒時，6 秒後就送出：兩者同時取得，不是先後取得 */
    @Test
    fun send_選單沒有回應而且憑證花6秒_6秒後送出() = testSummary {
        // Given
        var requestedAt = 0L
        backend.menu = { awaitCancellation() }
        backend.issue = {
            delay(6.seconds)
            makeIssued(it)
        }
        generator.script = { emitter ->
            requestedAt = testScope.currentTime
            emitter.emit("內容")
            AiSummaryResult.Completed
        }

        // When
        send(Started)
        testScope.testScheduler.advanceTimeBy(12.seconds)

        // Then
        expectMenuFault("Transport")
        receiveCompleteSummary()
        assertEquals(6_000, requestedAt)
    }

    // spectra-scenario: ai-order-summary / The backend no longer serves this app version
    /** 驗證選單只剩這個版本不支援的供應商時顯示不再提供，也沒有重試；不送出摘要請求，也不等待拿不到的憑證 */
    @Test
    fun send_選單沒有支援的供應商_顯示不再提供而且不送出請求() {
        val credentials = listOf<suspend (Int) -> AiCredentialIssueResult>(
            // 選單過期之後仍然可以使用
            { makeIssued(it, expiresAfterSeconds = 48 * 3_600) },
            // 第一個到期之後一直拿不到新的
            { if (it == 1) makeIssued(it) else awaitCancellation() },
        )
        for (issue in credentials) {
            generator.requests.clear()
            backend.requestedProviderIds.clear()
            testSummary {
                // Given
                backend.issue = issue
                backend.menu = { makeMenu("claude-sonnet-5-6") }
                generator.script = { emitter ->
                    emitter.emit("內容")
                    AiSummaryResult.Completed
                }
                send(Started)
                receiveCompleteSummary()
                testScope.testScheduler.advanceTimeBy(25.hours)
                backend.menu = { makeMenu("example-model", providerId = "example-provider") }

                // When
                send(AiSummaryIntent.RetryRequested) { copy(summaryText = "", phase = AiSummaryPhase.Streaming) }

                // Then
                receiveFailure(AiSummaryFailure.NotOffered, code = "NotOffered")
                assertFalse(AiSummaryPhase.Failed(AiSummaryFailure.NotOffered).canRetry)
                assertEquals(1, generator.requests.size)
            }
            storage.values.clear()
        }
    }

    // spectra-scenario: ai-order-summary / A user's own key with a model of the menu
    /** 驗證有自己的金鑰而且從選單選過模型時，以選擇的模型與自己的金鑰送出，不向後端取得憑證 */
    @Test
    fun send_有自己的金鑰而且選過模型_以選擇的模型與自己的金鑰送出() = testSummary(chosenModel = "claude-haiku-5-5") {
        // Given
        val ownKey = SecretText("$plainKey-own")
        ownKeys.credentials["anthropic"] = ownKey
        backend.menu = { makeMenu("claude-sonnet-5-6", "claude-haiku-5-5") }
        generator.script = { emitter ->
            emitter.emit("內容")
            AiSummaryResult.Completed
        }

        // When
        send(Started)
        receiveCompleteSummary()

        // Then
        val expected = AiSummaryRequest(
            prompt = prompt,
            providerId = "anthropic",
            model = "claude-haiku-5-5",
            credential = AiCredential(AiCredentialType.API_KEY, ownKey),
        )
        assertEquals(listOf(expected), generator.requests)
        assertEquals(emptyList(), backend.requestedProviderIds)
    }

    // spectra-scenario: api-key-handling / The backend no longer serves this app version and a key is saved
    /** 驗證選單只剩這個版本不支援的供應商時，仍以自己的金鑰產生：使用選擇的模型，沒有選過時使用內建的預設模型 */
    @Test
    fun send_選單沒有支援的供應商但有自己的金鑰_以自己的金鑰產生() {
        val ownKey = SecretText("$plainKey-own")
        ownKeys.credentials["anthropic"] = ownKey
        for ((chosenModel, model) in listOf("claude-haiku-5-5" to "claude-haiku-5-5", null to "claude-sonnet-5-6")) {
            testSummary(chosenModel) {
                // Given
                backend.menu = { makeMenu("example-model", providerId = "example-provider") }
                generator.script = { emitter ->
                    emitter.emit("內容")
                    AiSummaryResult.Completed
                }

                // When
                send(Started)
                receiveCompleteSummary()

                // Then
                val request = generator.requests.last()
                assertEquals(AiCredential(AiCredentialType.API_KEY, ownKey), request.credential)
                assertEquals(model, request.model)
                assertEquals(emptyList(), backend.requestedProviderIds)
            }
        }
    }

    // spectra-scenario: api-key-handling / The backend cannot be reached and a key is saved
    /** 驗證選單過期而且後端沒有回應時，5 秒後以自己的金鑰與上次選單的預設模型送出 */
    @Test
    fun send_後端沒有回應但有自己的金鑰_5秒後以自己的金鑰送出() = testSummary {
        // Given
        var requestedAt = 0L
        val ownKey = SecretText("$plainKey-own")
        ownKeys.credentials["anthropic"] = ownKey
        backend.menu = { makeMenu("claude-haiku-5-5", "claude-sonnet-5-6") }
        generator.script = { emitter ->
            requestedAt = testScope.currentTime
            emitter.emit("內容")
            AiSummaryResult.Completed
        }
        send(Started)
        receiveCompleteSummary()
        testScope.testScheduler.advanceTimeBy(25.hours)
        backend.menu = { awaitCancellation() }

        // When
        val retriedAt = testScope.currentTime
        send(AiSummaryIntent.RetryRequested) { copy(summaryText = "", phase = AiSummaryPhase.Streaming) }
        testScope.testScheduler.advanceTimeBy(6.seconds)

        // Then
        expectMenuFault("Transport")
        receiveCompleteSummary()
        val request = generator.requests.last()
        assertEquals(5_000, requestedAt - retriedAt)
        assertEquals(AiCredential(AiCredentialType.API_KEY, ownKey), request.credential)
        assertEquals("claude-haiku-5-5", request.model)
        assertEquals(emptyList(), backend.requestedProviderIds)
    }

    // spectra-scenario: ai-order-summary / Service or transport error / failure while obtaining the credential
    // spectra-scenario: ai-order-summary / The device does not support app verification
    // spectra-scenario: api-key-handling / The backend issues a type that the app does not know
    // spectra-scenario: api-key-handling / Issuing is paused
    // spectra-scenario: android-app / The backend cannot be reached and no credential is available
    /** 驗證取得憑證失敗時顯示對應的原因、不送出摘要請求，只有後端不再提供時沒有重試 */
    @Test
    fun send_取得憑證失敗_顯示對應的原因而且不送出請求() {
        // App Check 給不出 token 與換新後仍被拒絕，平台都回報成 `AppVerificationFailed`
        val cases = listOf(
            Triple(NetworkFailure.AppVerificationFailed, "AppVerificationFailed", true),
            Triple(NetworkFailure.Transport, "Transport", true),
            Triple(NetworkFailure.Http(statusCode = 429), "Http", true),
            Triple(NetworkFailure.Http(statusCode = 503), "Http", true),
            Triple(NetworkFailure.Decoding, "Decoding", true),
        ).map { (failure, code, canRetry) ->
            CredentialFailureCase(
                AiCredentialIssueResult.Failed(failure),
                AiSummaryFailure.Service(failure),
                code,
                canRetry,
            )
        } + listOf(
            AiCredentialIssueResult.NotOffered,
            makeIssued(1, type = "example_future_type"),
        ).map { CredentialFailureCase(it, AiSummaryFailure.NotOffered, "NotOffered", canRetry = false) }
        for (case in cases) {
            testSummary {
                // Given
                backend.issue = { case.answer }

                // When
                send(Started)

                // Then
                receiveFailure(case.reason, case.code)
                assertEquals(case.canRetry, AiSummaryPhase.Failed(case.reason).canRetry)
            }
        }
        assertEquals(emptyList(), generator.requests)
    }

    // spectra-scenario: ai-order-summary / The backend cannot be reached and no credential is in memory
    // spectra-scenario: ai-order-summary / Service or transport error / failure while obtaining the credential
    // spectra-scenario: android-app / The backend cannot be reached and no credential is available
    /** 驗證等待憑證超過 20 秒時顯示連線問題，而且不送出摘要請求 */
    @Test
    fun send_超過20秒沒有拿到憑證_顯示連線問題() = testSummary {
        // Given
        backend.issue = { awaitCancellation() }
        send(Started)
        testScope.testScheduler.runCurrent()

        // When
        testScope.testScheduler.advanceTimeBy(20.seconds)

        // Then
        receiveFailure(AiSummaryFailure.Service(NetworkFailure.Transport), code = "Transport")
        assertEquals(emptyList(), generator.requests)
    }

    // spectra-scenario: ai-order-summary / Obtaining the credential takes several seconds
    /** 驗證等待憑證的 6 秒不計入時間上限，之後串流 28 秒仍然完整 */
    @Test
    fun send_取得憑證花6秒且串流28秒_摘要完整() = testSummary {
        // Given
        backend.issue = {
            delay(6.seconds)
            makeIssued(it)
        }
        generator.script = { emitter ->
            delay(28.seconds)
            emitter.emit("內容")
            AiSummaryResult.Completed
        }
        send(Started)

        // When
        testScope.testScheduler.advanceTimeBy(34.seconds)

        // Then
        receiveText("內容")
        receive(SummaryFinished(isTruncated = false)) { copy(phase = AiSummaryPhase.Finished(isTruncated = false)) }
    }

    /** 驗證後端的平台實作丟出例外時顯示無法分類的失敗，紀錄沒有例外的內容，也不送出請求 */
    @Test
    fun send_取得憑證丟出例外_顯示無法分類的失敗() = testSummary {
        // Given
        backend.issue = { error("$plainKey $prompt") }

        // When
        send(Started)

        // Then
        receiveFailure(AiSummaryFailure.Service(NetworkFailure.Unclassified), code = "Unclassified")
        assertEquals(emptyList(), generator.requests)
    }

    // spectra-scenario: api-key-handling / The provider ended the credential early
    /** 驗證憑證被拒絕後換到新的時，清除已收到的文字並重做一次，時間上限重新計算，沒有出現失敗；下一次摘要沿用新的憑證 */
    @Test
    fun send_憑證被拒絕後換到新的_重做一次並完成() = testSummary {
        // Given
        generator.script = { emitter ->
            delay(20.seconds)
            if (generator.requests.size == 1) {
                emitter.emit("第一次的文字")
                AiSummaryResult.Failed(NetworkFailure.InvalidKey)
            } else {
                emitter.emit("第二次的文字")
                AiSummaryResult.Completed
            }
        }
        send(Started)

        // When
        testScope.testScheduler.advanceTimeBy(41.seconds)

        // Then
        receiveText("第一次的文字")
        receive(SummaryRestarted) { copy(summaryText = "") }
        receiveText("第二次的文字")
        receive(SummaryFinished(isTruncated = false)) { copy(phase = AiSummaryPhase.Finished(isTruncated = false)) }
        send(AiSummaryIntent.RetryRequested) { copy(summaryText = "", phase = AiSummaryPhase.Streaming) }
        testScope.testScheduler.advanceTimeBy(21.seconds)
        receiveText("第二次的文字")
        receive(SummaryFinished(isTruncated = false)) { copy(phase = AiSummaryPhase.Finished(isTruncated = false)) }
        assertEquals(
            listOf(makeCredential(1), makeCredential(2), makeCredential(2)),
            generator.requests.map { it.credential },
        )
        assertEquals(2, backend.requestedProviderIds.size)
    }

    // spectra-scenario: api-key-handling / The backend still issues the rejected credential
    // spectra-scenario: ai-order-summary / Service or transport error / chat client failure mapping
    /** 驗證後端仍給同一個憑證時只送出一次摘要請求並顯示驗證失敗，下一次摘要重新取得憑證 */
    @Test
    fun send_後端仍給被拒絕的憑證_顯示驗證失敗而且下一次重新取得() = testSummary {
        // Given
        backend.issue = { makeIssued(if (it < 3) 1 else it) }
        generator.script = { AiSummaryResult.Failed(NetworkFailure.InvalidKey) }

        // When
        send(Started)
        receiveFailure(AiSummaryFailure.Service(NetworkFailure.InvalidKey), code = "InvalidKey")
        val counts = generator.requests.size to backend.requestedProviderIds.size
        generator.script = { emitter ->
            emitter.emit("內容")
            AiSummaryResult.Completed
        }
        send(AiSummaryIntent.RetryRequested) { copy(phase = AiSummaryPhase.Streaming) }

        // Then
        receiveText("內容")
        receive(SummaryFinished(isTruncated = false)) { copy(phase = AiSummaryPhase.Finished(isTruncated = false)) }
        assertEquals(1 to 2, counts)
        assertEquals(listOf(makeCredential(1), makeCredential(3)), generator.requests.map { it.credential })
    }

    // spectra-scenario: api-key-handling / The provider rejects the new credential as well
    /** 驗證換到的憑證也被拒絕時不再換新並顯示驗證失敗，下一次摘要重新取得憑證 */
    @Test
    fun send_換到的憑證也被拒絕_顯示驗證失敗而且下一次重新取得() = testSummary {
        // Given
        generator.script = { AiSummaryResult.Failed(NetworkFailure.InvalidKey) }

        // When
        send(Started)
        receive(SummaryRestarted)
        receiveFailure(AiSummaryFailure.Service(NetworkFailure.InvalidKey), code = "InvalidKey")
        val counts = generator.requests.size to backend.requestedProviderIds.size
        generator.script = { emitter ->
            emitter.emit("內容")
            AiSummaryResult.Completed
        }
        send(AiSummaryIntent.RetryRequested) { copy(phase = AiSummaryPhase.Streaming) }

        // Then
        receiveText("內容")
        receive(SummaryFinished(isTruncated = false)) { copy(phase = AiSummaryPhase.Finished(isTruncated = false)) }
        assertEquals(2 to 2, counts)
        assertEquals((1..3).map(::makeCredential), generator.requests.map { it.credential })
    }

    // spectra-scenario: ai-order-summary / Service or transport error / chat client failure mapping
    /** 驗證憑證被拒絕後換新失敗時顯示換新的失敗原因，只送出一次摘要請求 */
    @Test
    fun send_憑證被拒絕後換新失敗_顯示換新的失敗原因() {
        val cases = listOf(
            CredentialFailureCase(
                AiCredentialIssueResult.Failed(NetworkFailure.Transport),
                AiSummaryFailure.Service(NetworkFailure.Transport),
                code = "Transport",
                canRetry = true,
            ),
            CredentialFailureCase(
                AiCredentialIssueResult.NotOffered,
                AiSummaryFailure.NotOffered,
                code = "NotOffered",
                canRetry = false,
            ),
        )
        for (case in cases) {
            testSummary {
                // Given
                backend.requestedProviderIds.clear()
                backend.issue = { if (it == 1) makeIssued(it) else case.answer }
                generator.script = { AiSummaryResult.Failed(NetworkFailure.InvalidKey) }

                // When
                send(Started)

                // Then
                receiveFailure(case.reason, case.code)
            }
        }
        assertEquals(cases.size, generator.requests.size)
    }

    // spectra-scenario: api-key-handling / The AI provider denies permission
    // spectra-scenario: ai-order-summary / Service or transport error / chat client failure mapping
    /** 驗證沒有權限時只送出一次摘要請求、不換新憑證，下一次摘要使用同一個憑證 */
    @Test
    fun send_沒有權限_不換新憑證而且下一次沿用() = testSummary {
        // Given
        generator.script = { AiSummaryResult.Failed(NetworkFailure.PermissionDenied) }

        // When
        send(Started)
        receiveFailure(AiSummaryFailure.Service(NetworkFailure.PermissionDenied), code = "PermissionDenied")
        val requestCount = generator.requests.size
        send(AiSummaryIntent.RetryRequested) { copy(phase = AiSummaryPhase.Streaming) }
        receiveFailure(AiSummaryFailure.Service(NetworkFailure.PermissionDenied), code = "PermissionDenied")

        // Then
        assertEquals(1, requestCount)
        assertEquals(List(2) { makeCredential(1) }, generator.requests.map { it.credential })
        assertEquals(1, backend.requestedProviderIds.size)
    }

    // spectra-scenario: api-key-handling / The provider rejects the user's key
    // spectra-scenario: api-key-handling / The provider denies permission to the user's key
    /** 驗證自己的金鑰被拒絕或沒有權限時只送出一次請求，不向後端取得憑證，存過的金鑰不變 */
    @Test
    fun send_自己的金鑰被拒絕_不改用發放的憑證而且金鑰不變() {
        val ownKey = SecretText("$plainKey-own")
        for (failure in listOf(NetworkFailure.InvalidKey, NetworkFailure.PermissionDenied)) {
            testSummary {
                // Given
                ownKeys.credentials["anthropic"] = ownKey
                generator.script = { AiSummaryResult.Failed(failure) }
                generator.requests.clear()

                // When
                send(Started)
                receiveFailure(AiSummaryFailure.OwnKeyRejected, code = "OwnKeyRejected")

                // Then
                assertEquals(
                    listOf(AiCredential(AiCredentialType.API_KEY, ownKey)),
                    generator.requests.map { it.credential },
                )
                assertEquals(emptyList(), backend.requestedProviderIds)
                assertEquals(mapOf("anthropic" to ownKey), ownKeys.credentials.toMap())
            }
        }
    }

    /** 驗證更換自己的金鑰之後，重試使用新的那一把 */
    @Test
    fun send_更換自己的金鑰後重試_使用新的金鑰() = testSummary {
        // Given
        ownKeys.credentials["anthropic"] = SecretText("$plainKey-old")
        generator.script = { AiSummaryResult.Failed(NetworkFailure.InvalidKey) }
        send(Started)
        receiveFailure(AiSummaryFailure.OwnKeyRejected, code = "OwnKeyRejected")
        ownKeys.credentials["anthropic"] = SecretText("$plainKey-new")
        generator.script = { emitter ->
            emitter.emit("內容")
            AiSummaryResult.Completed
        }

        // When
        send(AiSummaryIntent.RetryRequested) { copy(phase = AiSummaryPhase.Streaming) }
        receiveText("內容")
        receive(SummaryFinished(isTruncated = false)) { copy(phase = AiSummaryPhase.Finished(isTruncated = false)) }

        // Then
        assertEquals(
            listOf("$plainKey-old", "$plainKey-new"),
            generator.requests.map { it.credential.secret.reveal() },
        )
    }

    /** 驗證使用自己的金鑰時，和憑證無關的失敗顯示原本的原因 */
    @Test
    fun send_使用自己的金鑰遇到配額用完_顯示配額用完() = testSummary {
        // Given
        ownKeys.credentials["anthropic"] = SecretText("$plainKey-own")
        generator.script = { AiSummaryResult.Failed(NetworkFailure.QuotaExceeded) }

        // When
        send(Started)

        // Then
        receiveFailure(AiSummaryFailure.Service(NetworkFailure.QuotaExceeded), code = "QuotaExceeded")
    }

    // spectra-scenario: ai-order-summary / Service or transport error / chat client failure mapping
    /** 驗證產生器回報的每種失敗都原樣成為失敗的原因，紀錄只有種類、沒有代碼 */
    @Test
    fun send_產生器回報各種失敗_顯示對應的原因() {
        val codes = listOf<Pair<NetworkFailure, String>>(
            NetworkFailure.PermissionDenied to "PermissionDenied",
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

    // spectra-scenario: ai-order-summary / Service or transport error / chat client failure mapping
    /** 驗證產生器回報無法分類的失敗或丟出例外時，都顯示無法分類的失敗 */
    @Test
    fun send_產生器丟出例外或回報無法分類_顯示無法分類的失敗() {
        val scripts = listOf<suspend (AiSummaryEmitter) -> AiSummaryResult>(
            { AiSummaryResult.Failed(NetworkFailure.Unclassified) },
            { error("產生失敗") },
        )
        for (script in scripts) {
            testSummary {
                // Given
                generator.script = script

                // When
                send(Started)

                // Then
                receiveFailure(AiSummaryFailure.Service(NetworkFailure.Unclassified), code = "Unclassified")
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

    /** 驗證取得憑證失敗後重試時重新取得，成功後可以產生摘要 */
    @Test
    fun send_取得憑證失敗後重試_重新取得並完成() = testSummary {
        // Given
        generator.script = { emitter ->
            emitter.emit("內容")
            AiSummaryResult.Completed
        }
        backend.issue = { if (it == 1) AiCredentialIssueResult.Failed(NetworkFailure.Transport) else makeIssued(it) }
        send(Started)
        receiveFailure(AiSummaryFailure.Service(NetworkFailure.Transport), code = "Transport")

        // When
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
        generator.script = { AiSummaryResult.Failed(NetworkFailure.Unclassified) }
        send(Started)
        receiveFailure(AiSummaryFailure.Service(NetworkFailure.Unclassified), code = "Unclassified")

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
            credentials = makeResolver(),
            menus = makeMenus(),
            selection = AiModelSelection(allowsCustomModels = false),
            prompt = prompt,
            providerId = "anthropic",
            chosenModel = null,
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

    /** 驗證不論完成、失敗、丟出例外或逾時，狀態、意圖、輸出與錯誤紀錄印出來都沒有憑證與摘要指令 */
    @Test
    fun reduce_各種結束方式_印出的內容沒有憑證與指令() {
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
                    assertFalse(plainKey in text, "印出的內容含有憑證")
                    assertFalse(prompt in text, "印出的內容含有摘要指令")
                }
                store.close()
            }
        }
        // 憑證被拒絕的那一種多一次換新之後的請求
        assertEquals(scripts.size + 1, generator.requests.size)
    }

    // spectra-scenario: shared-presentation-store / An issued credential in a test failure
    /** 驗證測試失敗時，`StoreTester` 列出的內容沒有憑證與摘要指令 */
    @Test
    fun testStore_沒有說明回報的失敗_訊息沒有憑證與指令() {
        // Given
        generator.script = { AiSummaryResult.Failed(NetworkFailure.InvalidKey) }

        // When
        val failure = assertFailsWith<AssertionError> { testSummary { send(Started) } }

        // Then
        val message = failure.message.orEmpty()
        assertContains(message, "- 意圖 SummaryFailed")
        assertContains(message, "- 錯誤 LOAD_FAILED")
        assertFalse(plainKey in message, "失敗訊息含有憑證")
        assertFalse(prompt in message, "失敗訊息含有摘要指令")
        assertEquals(2, generator.requests.size)
    }

    /**
     * 以窮舉的方式測試 AI 摘要的 reducer，產生器是 [generator]
     *
     * @param chosenModel 使用者選擇的模型；`null` 代表跟隨預設
     * @param runningEffects 測試結束時預期還在執行的副作用
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testSummary(
        chosenModel: String? = null,
        runningEffects: Set<EffectKey> = emptySet(),
        body: suspend StoreTester<AiSummaryState, AiSummaryIntent, AiSummaryOutput>.() -> Unit,
    ): TestResult = testStore(makeReducer = { makeReducer(chosenModel) }, runningEffects = runningEffects, body = body)

    /**
     * 建立受測的 reducer，供應商固定
     *
     * @param chosenModel 使用者選擇的模型；`null` 代表跟隨預設
     * @return 使用 [generator] 與 [backend] 的 reducer
     */
    private fun TestScope.makeReducer(chosenModel: String? = null): AiSummaryReducer = AiSummaryReducer(
        generator = generator,
        credentials = makeResolver(),
        menus = makeMenus(),
        selection = AiModelSelection(allowsCustomModels = false),
        prompt = prompt,
        providerId = "anthropic",
        chosenModel = chosenModel,
    )

    /**
     * 建立使用 [ownKeys] 與 [backend] 的憑證規則，時間是測試的虛擬時間
     *
     * @return 記憶體內還沒有憑證的 [AiCredentialResolver]
     */
    private fun TestScope.makeResolver(): AiCredentialResolver =
        AiCredentialResolver(ownKeys, IssuedAiCredentialSource(backend, backgroundScope, makeClock()))

    /**
     * 建立使用 [backend] 與 [storage] 的模型選單，時間是測試的虛擬時間
     *
     * @return 使用 [storage] 已保存選單的 [AiModelMenuRepository]
     */
    private fun TestScope.makeMenus(): AiModelMenuRepository =
        AiModelMenuRepository(backend, storage, backgroundScope, makeClock())

    /**
     * 建立跟著測試的虛擬時間前進的時鐘
     *
     * @return 時鐘
     */
    private fun TestScope.makeClock(): Clock = object : Clock {
        override fun now(): Instant = Instant.fromEpochMilliseconds(currentTime)
    }

    /**
     * 建立只有一個供應商的選單
     *
     * @param models 模型代碼，第一個是預設
     * @param providerId 供應商代碼
     * @return 成功的回應
     */
    private fun makeMenu(vararg models: String, providerId: String = "anthropic"): AiModelMenuResult =
        AiModelMenuResult.Success(
            listOf(AiMenuProvider(providerId, models.first(), models.map { AiMenuModel(it, "Example $it") })),
        )

    /**
     * 建立第幾個憑證，每一個的內容都不同
     *
     * @param number 第幾個
     * @return 短效 token
     */
    private fun makeCredential(number: Int): AiCredential =
        AiCredential(AiCredentialType.ACCESS_TOKEN, SecretText("$plainKey-$number"))

    /**
     * 建立後端發放第幾個憑證的回應
     *
     * @param number 第幾個，內容和 [makeCredential] 相同
     * @param type 憑證種類的原文
     * @param expiresAfterSeconds 幾秒後到期；沒有指定時是一小時內
     * @return 發放成功的回應
     */
    private fun makeIssued(
        number: Int,
        type: String = "access_token",
        expiresAfterSeconds: Long = 3_540,
    ): AiCredentialIssueResult =
        AiCredentialIssueResult.Issued(IssuedAiCredential(type, SecretText("$plainKey-$number"), expiresAfterSeconds))

    /**
     * 說明收到一段文字，它接在目前的摘要後面
     *
     * @param text 收到的文字
     */
    private fun StoreTester<AiSummaryState, AiSummaryIntent, AiSummaryOutput>.receiveText(text: String) {
        receive(SummaryTextReceived(text)) { copy(summaryText = summaryText + text) }
    }

    /** 說明只收到一段「內容」的摘要完整產生 */
    private fun StoreTester<AiSummaryState, AiSummaryIntent, AiSummaryOutput>.receiveCompleteSummary() {
        receiveText("內容")
        receive(SummaryFinished(isTruncated = false)) { copy(phase = AiSummaryPhase.Finished(isTruncated = false)) }
    }

    /**
     * 說明更新模型選單失敗的紀錄
     *
     * @param code 紀錄裡的失敗種類
     */
    private fun StoreTester<AiSummaryState, AiSummaryIntent, AiSummaryOutput>.expectMenuFault(code: String) {
        expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：STREAM_SUMMARY，AiModelMenu $code")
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

    /**
     * 一種取得憑證失敗的情形
     *
     * @property answer 後端的回應
     * @property reason 預期顯示的原因
     * @property code 預期寫進紀錄的失敗種類
     * @property canRetry 是否提供重試
     */
    private class CredentialFailureCase(
        val answer: AiCredentialIssueResult,
        val reason: AiSummaryFailure,
        val code: String,
        val canRetry: Boolean,
    )

    /**
     * 依 [issue] 發放憑證、依 [menu] 提供選單的後端
     *
     * @property issue 收到憑證請求時的回應，參數是第幾次請求 (從 1 開始)
     * @property menu 收到選單請求時的回應
     */
    private class FakeBackendAiService(
        var menu: suspend () -> AiModelMenuResult,
        var issue: suspend (Int) -> AiCredentialIssueResult,
    ) : BackendAiService {

        /** 收到選單請求的次數 */
        var menuRequestCount = 0
            private set

        /** 依序收到的憑證請求的供應商代碼 */
        val requestedProviderIds = mutableListOf<String>()

        /**
         * 記下請求並回傳 [issue] 的結果
         *
         * @param providerId 供應商代碼
         * @return [issue] 的結果
         */
        override suspend fun issueCredential(providerId: String): AiCredentialIssueResult {
            requestedProviderIds += providerId
            return issue(requestedProviderIds.size)
        }

        /**
         * 記下請求並回傳 [menu] 的結果
         *
         * @return [menu] 的結果
         */
        override suspend fun fetchModelMenu(): AiModelMenuResult {
            menuRequestCount += 1
            return menu()
        }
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
