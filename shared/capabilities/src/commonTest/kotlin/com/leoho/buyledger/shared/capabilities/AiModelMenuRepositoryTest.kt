@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.capabilities

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Duration
import kotlin.time.Duration.Companion.hours
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Duration.Companion.seconds
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.cancel
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.delay
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.currentTime
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest

/** 測試 [AiModelMenuRepository] 何時使用保存的選單、何時向後端更新 */
class AiModelMenuRepositoryTest {

    /** 保存選單的鍵值儲存 */
    private val storage = InMemoryPreferenceStorage()

    /** 驗證從未收到時向後端取得，24 小時內不再詢問，App 重新啟動後仍使用保存的內容 */
    @Test
    fun obtain_從未收到_取得後保存24小時() = runTest {
        // Given
        val service = makeService { makeSuccess("model-$it") }
        val repository = makeRepository(service)

        // When
        val first = repository.obtain(NO_LIMIT)
        advanceTimeBy(24.hours)
        val second = repository.obtain(NO_LIMIT)
        val relaunched = makeRepository(service)
        val third = relaunched.obtain(NO_LIMIT)

        // Then
        assertEquals(List(3) { AiModelMenuLookup(makeMenu("model-1"), failure = null) }, listOf(first, second, third))
        assertEquals(makeMenu("model-1"), relaunched.current())
        assertEquals(1, service.menuRequestCount)
    }

    /** 驗證超過 24 小時後重新取得並換成新的 */
    @Test
    fun obtain_超過24小時_更新成新的選單() = runTest {
        // Given
        val service = makeService { makeSuccess("model-$it") }
        val repository = makeRepository(service)
        repository.obtain(NO_LIMIT)
        advanceTimeBy(24.hours + 1.milliseconds)

        // When
        val lookup = repository.obtain(NO_LIMIT)

        // Then
        assertEquals(AiModelMenuLookup(makeMenu("model-2"), failure = null), lookup)
        assertEquals(makeMenu("model-2"), makeRepository(service).current())
    }

    // spectra-scenario: ai-order-summary / The menu cannot be refreshed
    /** 驗證過期後更新失敗時沿用上次的選單並回報原因，下一次再試 */
    @Test
    fun obtain_過期後更新失敗_沿用上次的選單() = runTest {
        // Given
        val service = makeService {
            if (it == 2) AiModelMenuResult.Failed(NetworkFailure.Http(503)) else makeSuccess("model-$it")
        }
        val repository = makeRepository(service)
        repository.obtain(NO_LIMIT)
        advanceTimeBy(48.hours)

        // When
        val lookups = listOf(repository.obtain(NO_LIMIT), repository.obtain(NO_LIMIT))

        // Then
        assertEquals(
            listOf(
                AiModelMenuLookup(makeMenu("model-1"), NetworkFailure.Http(503)),
                AiModelMenuLookup(makeMenu("model-3"), failure = null),
            ),
            lookups,
        )
    }

    /** 驗證從未收到又取得失敗時沒有選單，也不保存任何內容 */
    @Test
    fun obtain_從未收到又取得失敗_沒有選單() = runTest {
        // Given
        val service = makeService { AiModelMenuResult.Failed(NetworkFailure.Transport) }

        // When
        val lookup = makeRepository(service).obtain(NO_LIMIT)

        // Then
        assertEquals(AiModelMenuLookup(menu = null, NetworkFailure.Transport), lookup)
        assertEquals(emptyMap(), storage.values)
    }

    /** 驗證等待超過上限時沿用上次的選單，之後才收到的留給下一次 */
    @Test
    fun obtain_超過等待上限_沿用上次的選單且保存晚到的() = runTest {
        // Given
        val service = makeService {
            if (it > 1) delay(8.seconds)
            makeSuccess("model-$it")
        }
        val repository = makeRepository(service)
        repository.obtain(NO_LIMIT)
        advanceTimeBy(48.hours)
        val startedAt = currentTime

        // When
        val late = repository.obtain(5.seconds)
        val waited = currentTime - startedAt
        advanceTimeBy(3.seconds)
        runCurrent()
        val next = repository.obtain(5.seconds)

        // Then
        assertEquals(AiModelMenuLookup(makeMenu("model-1"), NetworkFailure.Transport), late)
        assertEquals(5_000, waited)
        assertEquals(AiModelMenuLookup(makeMenu("model-2"), failure = null), next)
        assertEquals(2, service.menuRequestCount)
    }

    /** 驗證同時需要選單時只請求一次，其中一個取消不影響另一個 */
    @Test
    fun obtain_同時兩個且取消一個_共用請求而且另一個照常取得() = runTest {
        // Given
        val answer = CompletableDeferred<AiModelMenuResult>()
        val service = makeService { answer.await() }
        val repository = makeRepository(service)
        val cancelled = async { repository.obtain(NO_LIMIT) }
        val waiting = async { repository.obtain(NO_LIMIT) }
        runCurrent()

        // When
        cancelled.cancelAndJoin()
        answer.complete(makeSuccess("model-1"))

        // Then
        assertEquals(AiModelMenuLookup(makeMenu("model-1"), failure = null), waiting.await())
        assertEquals(1, service.menuRequestCount)
    }

    /** 驗證裝置時鐘被調到收到選單之前時重新取得 */
    @Test
    fun obtain_時鐘往回調_重新取得() = runTest {
        // Given
        val service = makeService { makeSuccess("model-$it") }
        val clock = VirtualClock(this)
        val repository = makeRepository(service, clock)
        repository.obtain(NO_LIMIT)
        clock.adjustment = (-1).seconds

        // When
        val lookup = repository.obtain(NO_LIMIT)

        // Then
        assertEquals(AiModelMenuLookup(makeMenu("model-2"), failure = null), lookup)
    }

    /** 驗證要求重試時不論上次何時收到都重新取得 */
    @Test
    fun refresh_選單還沒過期_仍重新取得() = runTest {
        // Given
        val service = makeService { makeSuccess("model-$it") }
        val repository = makeRepository(service)
        repository.obtain(NO_LIMIT)

        // When
        val lookup = repository.refresh()

        // Then
        assertEquals(AiModelMenuLookup(makeMenu("model-2"), failure = null), lookup)
    }

    /** 驗證保存的內容讀不懂時當作從未收到 */
    @Test
    fun current_保存的內容讀不懂_當作從未收到() = runTest {
        for (text in listOf("", "{}", "[]", """{"receivedAtEpochMillis":1,"providers":[{"id":"anthropic"}]}""")) {
            // Given
            storage.setString(AiModelMenuRepository.STORAGE_KEY, text)

            // When
            val menu = makeRepository(makeService { makeSuccess("model-1") }).current()

            // Then
            assertEquals(null, menu, text)
        }
    }

    /** 驗證平台丟出錯誤、保存失敗與 App 的範圍已經結束時都回報無法分類，不丟給呼叫端 */
    @Test
    fun obtain_發生未預期的錯誤_回報無法分類() = runTest {
        // Given
        val unwritable = object : PreferenceStorage by storage {
            override fun setString(key: String, value: String) = error("example-failure")
        }
        val closedScope = makeSupervisedScope().also { it.cancel() }
        val clock = VirtualClock(this)
        val repositories = listOf(
            makeRepository(makeService { error("example-failure") }),
            AiModelMenuRepository(makeService { makeSuccess("model-1") }, unwritable, makeSupervisedScope(), clock),
            AiModelMenuRepository(makeService { awaitCancellation() }, storage, closedScope, clock),
        )

        // When
        val lookups = repositories.map { it.obtain(NO_LIMIT) }

        // Then
        assertEquals(
            listOf(null, makeMenu("model-1"), null).map { AiModelMenuLookup(it, NetworkFailure.Unclassified) },
            lookups,
        )
    }

    /**
     * 建立請求在測試的背景範圍執行的儲存庫
     *
     * @param service 後端的替身
     * @param clock 現在時間的來源
     * @return 使用 [storage] 的儲存庫
     */
    private fun TestScope.makeRepository(
        service: BackendAiService,
        clock: VirtualClock = VirtualClock(this),
    ): AiModelMenuRepository = AiModelMenuRepository(service, storage, makeSupervisedScope(), clock)

    /**
     * 建立和正式環境相同、工作失敗時不互相影響的範圍
     *
     * @return 測試結束時取消的範圍
     */
    private fun TestScope.makeSupervisedScope(): CoroutineScope =
        CoroutineScope(backgroundScope.coroutineContext + SupervisorJob(backgroundScope.coroutineContext[Job]))

    /**
     * 建立只提供選單的後端
     *
     * @param menu 產生選單的回應，參數是第幾次請求 (從 1 開始)
     * @return 後端的替身
     */
    private fun makeService(menu: suspend (Int) -> AiModelMenuResult): FakeBackendAiService =
        FakeBackendAiService(menu = menu)

    /**
     * 建立只有一個模型的回應
     *
     * @param model 模型代碼
     * @return 成功的回應
     */
    private fun makeSuccess(model: String): AiModelMenuResult = AiModelMenuResult.Success(makeMenu(model).providers)

    /**
     * 建立只有一個模型的選單
     *
     * @param model 模型代碼
     * @return 選單
     */
    private fun makeMenu(model: String): AiModelMenu =
        AiModelMenu(listOf(AiMenuProvider("anthropic", model, listOf(AiMenuModel(model, "Example $model")))))

    /** 測試共用的固定值 */
    private companion object {

        /** 不設等待上限 */
        val NO_LIMIT = Duration.INFINITE
    }
}
