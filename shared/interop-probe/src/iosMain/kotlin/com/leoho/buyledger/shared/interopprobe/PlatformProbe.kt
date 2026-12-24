package com.leoho.buyledger.shared.interopprobe

import kotlin.coroutines.resume
import kotlin.time.Duration.Companion.milliseconds
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.buffer
import kotlinx.coroutines.flow.channelFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull

/** 呼叫 Swift 實作的介面 */
public class PlatformProbe {

    /**
     * 在呼叫端的執行緒呼叫同步介面
     *
     * @param platform Swift 的實作
     * @param key 要讀取的鍵
     * @return [platform] 回傳的內容；沒有內容時為 `null`
     */
    public fun read(platform: ProbeSyncPlatform, key: String): String? = platform.read(key)

    /**
     * 在背景 dispatcher 呼叫同步介面
     *
     * @param platform Swift 的實作
     * @param key 要讀取的鍵
     * @return [platform] 回傳的內容；沒有內容時為 `null`
     */
    public suspend fun readInBackground(platform: ProbeSyncPlatform, key: String): String? =
        withContext(Dispatchers.Default) { platform.read(key) }

    /**
     * 在背景 dispatcher 呼叫 `suspend` 成員
     *
     * @param platform Swift 的實作
     * @param key 要載入的鍵
     * @return [platform] 載入到的內容
     */
    public suspend fun loadInBackground(platform: ProbeSuspendPlatform, key: String): String =
        withContext(Dispatchers.Default) { platform.load(key) }

    /**
     * 呼叫會失敗的 `suspend` 成員，取得 Kotlin 收到的例外訊息
     *
     * @param platform Swift 的實作
     * @param key 要載入的鍵
     * @return 例外的訊息；呼叫沒有失敗或例外沒有訊息時為 `null`
     * @throws kotlin.coroutines.cancellation.CancellationException 呼叫失敗，而且呼叫端的 coroutine 已經被取消時
     */
    public suspend fun loadFailureMessage(platform: ProbeSuspendPlatform, key: String): String? =
        try {
            platform.load(key)
            null
        } catch (error: Exception) {
            // Swift 自行拋出 `CancellationError` 時也會收到取消例外；只有自己真的被取消才往外傳
            currentCoroutineContext().ensureActive()
            error.message
        }

    /**
     * 限時呼叫 `suspend` 成員，超過時間就取消
     *
     * @param platform Swift 的實作
     * @param key 要載入的鍵
     * @param timeoutMillis 取消前等待的毫秒數
     * @return [platform] 載入到的內容；逾時時為 `null`
     */
    public suspend fun loadWithTimeout(platform: ProbeSuspendPlatform, key: String, timeoutMillis: Long): String? =
        withTimeoutOrNull(timeoutMillis.milliseconds) { platform.load(key) }

    /**
     * 呼叫 `suspend` 成員，逾時就取消，檢查取消之後是否仍收到值
     *
     * @param platform Swift 的實作
     * @param key 要載入的鍵
     * @param timeoutMillis 取消前等待的毫秒數
     * @return 取消之後仍收到的值；沒有逾時或沒有收到時為 `null`
     */
    public suspend fun valueReceivedAfterTimeout(
        platform: ProbeSuspendPlatform,
        key: String,
        timeoutMillis: Long,
    ): String? = valueAfterTimeout(timeoutMillis) { platform.load(key) }

    /**
     * 和 [valueReceivedAfterTimeout] 相同，但呼叫放在不可取消的範圍
     *
     * @param platform Swift 的實作
     * @param key 要載入的鍵
     * @param timeoutMillis 取消前等待的毫秒數
     * @return 逾時之後收到的值；沒有逾時時為 `null`
     */
    public suspend fun valueReceivedWithoutCancellation(
        platform: ProbeSuspendPlatform,
        key: String,
        timeoutMillis: Long,
    ): String? = valueAfterTimeout(timeoutMillis) { withContext(NonCancellable) { platform.load(key) } }

    /**
     * 限時呼叫以回呼回傳結果的介面，超過時間就取消
     *
     * 取消時呼叫 [ProbeCallbackPlatform.start] 所回傳工作的 [ProbeJob.cancel]
     *
     * @param platform Swift 的實作
     * @param key 要載入的鍵
     * @param timeoutMillis 取消前等待的毫秒數
     * @return 回呼交回的內容；逾時時為 `null`
     */
    public suspend fun loadWithCallback(
        platform: ProbeCallbackPlatform,
        key: String,
        timeoutMillis: Long,
    ): String? = withTimeoutOrNull(timeoutMillis.milliseconds) {
        suspendCancellableCoroutine { continuation ->
            val job = platform.start(key, ProbeCallback(continuation::resume))
            continuation.invokeOnCancellation { job.cancel() }
        }
    }

    /**
     * 收集 Swift 送出的所有值
     *
     * @param platform Swift 的實作
     * @param key 要觀察的鍵
     * @return 依送出順序排列的全部值
     */
    public suspend fun collectAll(platform: ProbeStreamPlatform, key: String): List<String> =
        values(platform, key).toList()

    /**
     * 收集 Swift 送出的值，收到第一個就取消
     *
     * @param platform Swift 的實作
     * @param key 要觀察的鍵
     * @return 第一個收到的值
     * @throws NoSuchElementException Swift 沒有送出任何值就返回時
     */
    public suspend fun collectFirst(platform: ProbeStreamPlatform, key: String): String =
        values(platform, key).first()

    /**
     * 把 Swift 送出的值包成串流
     *
     * 緩衝沒有上限，收集端來不及處理時值也不會被丟掉
     *
     * @param platform Swift 的實作
     * @param key 要觀察的鍵
     * @return 開始收集時才呼叫 [ProbeStreamPlatform.observe] 的串流，它返回後串流結束
     */
    private fun values(platform: ProbeStreamPlatform, key: String): Flow<String> =
        channelFlow { platform.observe(key, ProbeEmitter(channel)) }.buffer(Channel.UNLIMITED)

    /**
     * 限時執行 [load]，超過時間就取消，檢查取消之後是否仍收到值
     *
     * @param timeoutMillis 取消前等待的毫秒數
     * @param load 要限時執行的呼叫
     * @return 取消之後仍收到的值；沒有逾時或沒有收到時為 `null`
     */
    private suspend fun valueAfterTimeout(timeoutMillis: Long, load: suspend () -> String): String? {
        var received: String? = null
        val completed = withTimeoutOrNull(timeoutMillis.milliseconds) { received = load() }
        return received.takeIf { completed == null }
    }
}
