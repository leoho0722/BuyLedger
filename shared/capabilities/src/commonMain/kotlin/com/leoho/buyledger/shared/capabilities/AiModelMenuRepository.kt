package com.leoho.buyledger.shared.capabilities

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.async
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withTimeoutOrNull
import kotlin.concurrent.Volatile
import kotlin.coroutines.cancellation.CancellationException
import kotlin.time.Clock
import kotlin.time.Duration
import kotlin.time.Duration.Companion.hours
import kotlin.time.Instant

/**
 * 查詢模型選單的結果
 *
 * @property menu 可以使用的選單，更新失敗時是上次收到的；從未收到時為 `null`
 * @property failure 這次更新失敗的類別；沒有失敗或不需要更新時為 `null`
 */
public data class AiModelMenuLookup(val menu: AiModelMenu?, val failure: NetworkFailure?)

/**
 * 保存後端提供的模型選單，並決定何時重新取得
 *
 * 整個 App 共用一份：同時需要選單的畫面才會共用一次請求
 *
 * @property service 向後端取得選單的平台能力
 * @property storage 保存選單的鍵值儲存；選單是快取，不屬於使用者的偏好
 * @property scope 執行請求的範圍，壽命和 App 相同：呼叫端不再等待時請求照常進行，結果留給下一次
 * @property clock 現在時間的來源
 */
public class AiModelMenuRepository(
    private val service: BackendAiService,
    private val storage: PreferenceStorage,
    private val scope: CoroutineScope,
    private val clock: Clock,
) {

    /** 保護 [request] */
    private val mutex = Mutex()

    /** 進行中的請求，值是失敗的類別 */
    private var request: Deferred<NetworkFailure?>? = null

    /** 上次收到的選單 */
    @Volatile
    private var stored: StoredMenu? = storage
        .string(STORAGE_KEY)
        ?.let { AiModelMenuRecord.decode(it) }
        ?.let { StoredMenu(it.toMenu(), Instant.fromEpochMilliseconds(it.receivedAtEpochMillis)) }

    /**
     * 上次收到的選單，不詢問後端
     *
     * @return 選單；從未收到時為 `null`
     */
    public fun current(): AiModelMenu? = stored?.menu

    /**
     * 取得選單，超過 24 小時或從未收到時先向後端更新
     *
     * @param maximumWait 最多等待更新多久，超過時視為連線失敗
     * @return 可以使用的選單與更新失敗的類別
     * @throws CancellationException 呼叫端被取消時；請求照常進行
     */
    public suspend fun obtain(maximumWait: Duration): AiModelMenuLookup =
        if (stored?.isUsable(clock.now()) == true) AiModelMenuLookup(current(), failure = null) else update(maximumWait)

    /**
     * 不論上次何時收到都向後端更新，用在使用者要求重試
     *
     * @return 可以使用的選單與更新失敗的類別
     * @throws CancellationException 呼叫端被取消時；請求照常進行
     */
    public suspend fun refresh(): AiModelMenuLookup = update(Duration.INFINITE)

    /**
     * 等待進行中的請求，沒有時開始一次
     *
     * @param maximumWait 最多等待多久
     * @return 可以使用的選單與更新失敗的類別
     * @throws CancellationException 呼叫端被取消時；請求照常進行
     */
    private suspend fun update(maximumWait: Duration): AiModelMenuLookup {
        val pending = mutex.withLock { request ?: startRequest().also { request = it } }
        val isFinished = withTimeoutOrNull(maximumWait) { pending.join() } != null
        val failure = when {
            !isFinished -> NetworkFailure.Transport

            // App 的範圍已經結束，或保存時發生錯誤；`await` 會把它們丟給沒有被取消的呼叫端
            pending.isCancelled -> NetworkFailure.Unclassified

            else -> pending.await()
        }
        return AiModelMenuLookup(current(), failure)
    }

    /**
     * 開始一次請求，成功時保存收到的選單
     *
     * 呼叫時要持有 [mutex]：請求完成時才能確定自己已經是 [request]
     *
     * @return 進行中的請求
     */
    private fun startRequest(): Deferred<NetworkFailure?> = scope.async {
        val result = service.fetchModelMenuOrFailure()
        mutex.withLock {
            request = null
            when (result) {
                is AiModelMenuResult.Success -> {
                    keep(AiModelMenu(result.providers))
                    null
                }

                is AiModelMenuResult.Failed -> result.failure
            }
        }
    }

    /**
     * 換成新的選單並保存
     *
     * @param menu 剛收到的選單
     */
    private fun keep(menu: AiModelMenu) {
        val receivedAt = clock.now()
        stored = StoredMenu(menu, receivedAt)
        storage.setString(STORAGE_KEY, AiModelMenuRecord.from(menu, receivedAt.toEpochMilliseconds()).encoded())
    }

    /**
     * 收到過的選單
     *
     * @property menu 選單
     * @property receivedAt 收到的時刻
     */
    private class StoredMenu(val menu: AiModelMenu, private val receivedAt: Instant) {

        /**
         * 是否不需要更新
         *
         * @param now 現在時間
         * @return 收到後不超過 [MAXIMUM_AGE] 時為 `true`；時鐘被調到 [receivedAt] 之前時無法判斷，為 `false`
         */
        fun isUsable(now: Instant): Boolean = now - receivedAt in Duration.ZERO..MAXIMUM_AGE
    }

    /** 保存的規則 */
    internal companion object {

        /** 保存選單的鍵 */
        const val STORAGE_KEY = "cache.aiModelMenu"

        /** 收到後多久之內不重新取得 */
        val MAXIMUM_AGE = 24.hours
    }
}
