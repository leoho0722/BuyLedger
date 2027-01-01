@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.capabilities

import com.leoho.buyledger.shared.capabilities.AISummaryEvent.Chunk
import com.leoho.buyledger.shared.capabilities.AISummaryEvent.Finished
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.cancel
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 測試 [summaryEvents] 把產生器包成的串流 */
class AISummaryGeneratorTest {

    /** 送給產生器的請求 */
    private val request = AISummaryRequest(
        prompt = "prompt",
        providerId = AISummaryProviderOption.ANTHROPIC.id,
        model = AISummaryProviderOption.ANTHROPIC.defaultModel,
        credential = AICredential(AICredentialType.ACCESS_TOKEN, SecretText("fake-key")),
    )

    /** 驗證片段依送出的順序交付，最後交付產生器回傳的結果 */
    @Test
    fun summaryEvents_產生完成_依序交付片段與結果() = runTest {
        // Given
        val generator = MockAISummaryGenerator { emitter ->
            emitter.emit("第一段")
            emitter.emit("第二段")
            AISummaryResult.Completed
        }

        // When
        val events = generator.summaryEvents(request).toList()

        // Then
        assertEquals(listOf(Chunk("第一段"), Chunk("第二段"), Finished(AISummaryResult.Completed)), events)
        assertEquals(listOf(request), generator.requests)
    }

    /** 驗證產生器回報失敗時，已送出的片段之後交付失敗結果 */
    @Test
    fun summaryEvents_產生器回報失敗_保留片段並交付失敗() = runTest {
        // Given
        val failure = AISummaryResult.Failed(NetworkFailure.Http(statusCode = 429))
        val generator = MockAISummaryGenerator { emitter ->
            emitter.emit("第一段")
            failure
        }

        // When
        val events = generator.summaryEvents(request).toList()

        // Then
        assertEquals(listOf(Chunk("第一段"), Finished(failure)), events)
    }

    /** 驗證產生器丟出錯誤或自行丟出取消時，以沒有分類的失敗結束 */
    @Test
    fun summaryEvents_產生器丟出錯誤_交付沒有分類的失敗() = runTest {
        for (error in listOf(IllegalStateException("error"), CancellationException("cancelled"))) {
            // Given
            val generator = MockAISummaryGenerator { emitter ->
                emitter.emit("第一段")
                throw error
            }

            // When
            val events = generator.summaryEvents(request).toList()

            // Then
            assertEquals(
                listOf(Chunk("第一段"), Finished(AISummaryResult.Failed(NetworkFailure.Unclassified))),
                events,
            )
        }
    }

    // spectra-scenario: shared-presentation-store / Cancelling an AI summary
    /** 驗證收集端取消時產生器收到取消，之後送出的片段與結果都不交付 */
    @Test
    fun summaryEvents_收集端取消_產生器收到取消且不再交付() = runTest {
        // Given
        var isCancelled = false
        val generator = MockAISummaryGenerator { emitter ->
            emitter.emit("第一段")
            try {
                awaitCancellation()
            } finally {
                isCancelled = true
                emitter.emit("取消後")
            }
        }
        val events = mutableListOf<AISummaryEvent>()
        val job = launch { generator.summaryEvents(request).toList(events) }
        runCurrent()

        // When
        job.cancelAndJoin()

        // Then
        assertTrue(isCancelled)
        assertEquals(listOf<AISummaryEvent>(Chunk("第一段")), events)
    }

    /** 驗證收集端取消之後，已經在緩衝裡的片段也不交付 */
    @Test
    fun summaryEvents_收到片段後立刻取消_緩衝的片段不交付() = runTest {
        // Given
        var isCancelled = false
        val generator = MockAISummaryGenerator { emitter ->
            emitter.emit("第一段")
            emitter.emit("第二段")
            try {
                awaitCancellation()
            } finally {
                isCancelled = true
            }
        }
        val events = mutableListOf<AISummaryEvent>()

        // When
        val job = launch {
            generator.summaryEvents(request).collect {
                events += it
                cancel()
            }
        }
        job.join()

        // Then
        assertTrue(isCancelled)
        assertEquals(listOf<AISummaryEvent>(Chunk("第一段")), events)
    }

    /**
     * 依腳本送出片段的產生器
     *
     * @property script 收到請求時執行的內容
     */
    private class MockAISummaryGenerator(private val script: suspend (AISummaryEmitter) -> AISummaryResult) :
        AISummaryGenerator {

        /** 收到的請求 */
        val requests = mutableListOf<AISummaryRequest>()

        /**
         * 記下請求並執行腳本
         *
         * @param request 摘要請求
         * @param emitter 接收片段的物件
         * @return 腳本的結果
         */
        override suspend fun generate(request: AISummaryRequest, emitter: AISummaryEmitter): AISummaryResult {
            requests += request
            return script(emitter)
        }

        /**
         * 固定可以產生
         *
         * @return `true`
         */
        override fun isAvailable(): Boolean = true
    }
}
