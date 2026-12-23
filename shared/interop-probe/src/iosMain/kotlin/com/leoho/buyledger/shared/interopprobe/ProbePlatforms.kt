package com.leoho.buyledger.shared.interopprobe

import kotlinx.coroutines.channels.SendChannel

/** Swift 實作的同步介面 */
public interface ProbeSyncPlatform {

    /** 讀取 [key] 的內容；沒有時回傳 `null` */
    public fun read(key: String): String?
}

/** Swift 以 `async` 實作，只回傳一個結果的介面 */
public interface ProbeSuspendPlatform {

    /** 載入 [key] 的內容 */
    public suspend fun load(key: String): String
}

/** Swift 以 `async` 實作，會送出一串值的介面 */
public interface ProbeStreamPlatform {

    /** 有新的值時交給 [emitter]；不會再有值時返回 */
    public suspend fun observe(key: String, emitter: ProbeEmitter)
}

/** 由 Kotlin 建立並交給 Swift，用來送出一串值 */
public class ProbeEmitter internal constructor(private val channel: SendChannel<String>) {

    /** 送出一個值；`observe` 返回之前可以從任何執行緒呼叫 */
    public fun emit(value: String) {
        channel.trySend(value)
    }
}

/** Swift 以回呼回傳一個結果的介面；沒有採用，保留作為 `suspend` 成員失效時的退路 */
public interface ProbeCallbackPlatform {

    /** 開始載入 [key] 的內容，完成時交給 [callback]，回傳可以取消的工作 */
    public fun start(key: String, callback: ProbeCallback): ProbeJob
}

/** 由 Kotlin 建立並交給 Swift，用來回傳一個結果 */
public class ProbeCallback internal constructor(private val onComplete: (String) -> Unit) {

    /** 回傳結果；只能呼叫一次 */
    public fun complete(value: String) {
        onComplete(value)
    }
}

/** 由 Swift 建立，讓 Kotlin 取消進行中的工作 */
public interface ProbeJob {

    /** 取消工作 */
    public fun cancel()
}
