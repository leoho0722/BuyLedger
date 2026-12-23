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

    /** 在呼叫端的執行緒呼叫同步介面 */
    public fun read(platform: ProbeSyncPlatform, key: String): String? = platform.read(key)

    /** 在背景 dispatcher 呼叫同步介面 */
    public suspend fun readInBackground(platform: ProbeSyncPlatform, key: String): String? =
        withContext(Dispatchers.Default) { platform.read(key) }

    /** 在背景 dispatcher 呼叫 `suspend` 成員 */
    public suspend fun loadInBackground(platform: ProbeSuspendPlatform, key: String): String =
        withContext(Dispatchers.Default) { platform.load(key) }

    /** 呼叫會失敗的 `suspend` 成員，回傳 Kotlin 收到的例外訊息；沒有失敗時回傳 `null` */
    public suspend fun loadFailureMessage(platform: ProbeSuspendPlatform, key: String): String? =
        try {
            platform.load(key)
            null
        } catch (error: Exception) {
            // Swift 自行拋出 `CancellationError` 時也會收到取消例外；只有自己真的被取消才往外傳
            currentCoroutineContext().ensureActive()
            error.message
        }

    /** 呼叫 `suspend` 成員，超過 [timeoutMillis] 毫秒就取消並回傳 `null` */
    public suspend fun loadWithTimeout(platform: ProbeSuspendPlatform, key: String, timeoutMillis: Long): String? =
        withTimeoutOrNull(timeoutMillis.milliseconds) { platform.load(key) }

    /** 呼叫 `suspend` 成員，[timeoutMillis] 毫秒後取消，回傳取消之後仍收到的值 */
    public suspend fun valueReceivedAfterTimeout(
        platform: ProbeSuspendPlatform,
        key: String,
        timeoutMillis: Long,
    ): String? = valueAfterTimeout(timeoutMillis) { platform.load(key) }

    /** 和 [valueReceivedAfterTimeout] 相同，但呼叫放在不可取消的範圍 */
    public suspend fun valueReceivedWithoutCancellation(
        platform: ProbeSuspendPlatform,
        key: String,
        timeoutMillis: Long,
    ): String? = valueAfterTimeout(timeoutMillis) { withContext(NonCancellable) { platform.load(key) } }

    /** 呼叫以回呼回傳結果的介面，超過 [timeoutMillis] 毫秒就取消並回傳 `null` */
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

    /** 收集 Swift 送出的所有值 */
    public suspend fun collectAll(platform: ProbeStreamPlatform, key: String): List<String> =
        values(platform, key).toList()

    /** 收集 Swift 送出的值，收到第一個就取消 */
    public suspend fun collectFirst(platform: ProbeStreamPlatform, key: String): String =
        values(platform, key).first()

    private fun values(platform: ProbeStreamPlatform, key: String): Flow<String> =
        channelFlow { platform.observe(key, ProbeEmitter(channel)) }.buffer(Channel.UNLIMITED)

    /** [timeoutMillis] 毫秒後取消 [load]，回傳取消之後仍收到的值；沒有逾時或沒有收到時回傳 `null` */
    private suspend fun valueAfterTimeout(timeoutMillis: Long, load: suspend () -> String): String? {
        var received: String? = null
        val completed = withTimeoutOrNull(timeoutMillis.milliseconds) { received = load() }
        return received.takeIf { completed == null }
    }
}
