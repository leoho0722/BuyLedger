package com.leoho.buyledger.shared.interopprobe

import kotlinx.coroutines.channels.SendChannel

/** Swift 實作的同步介面 */
public interface ProbeSyncPlatform {

    /**
     * 讀取 [key] 的內容
     *
     * @param key 要讀取的鍵
     * @return 讀到的內容；沒有時為 `null`
     */
    public fun read(key: String): String?
}

/** Swift 以 `async` 實作，只回傳一個結果的介面 */
public interface ProbeSuspendPlatform {

    /**
     * 載入 [key] 的內容
     *
     * Swift 端拋出錯誤時，Kotlin 端收到例外
     *
     * @param key 要載入的鍵
     * @return 載入到的內容
     */
    public suspend fun load(key: String): String
}

/** Swift 以 `async` 實作，會送出一串值的介面 */
public interface ProbeStreamPlatform {

    /**
     * 有新的值時交給 [emitter]；不會再有值時返回
     *
     * @param key 要觀察的鍵
     * @param emitter 接收值的物件
     */
    public suspend fun observe(key: String, emitter: ProbeEmitter)
}

/**
 * 由 Kotlin 建立並交給 Swift，用來送出一串值
 *
 * @property channel 送出的值寫入的通道
 */
public class ProbeEmitter internal constructor(private val channel: SendChannel<String>) {

    /**
     * 送出一個值；`observe` 返回之前可以從任何執行緒呼叫
     *
     * @param value 要送出的值
     */
    public fun emit(value: String) {
        channel.trySend(value)
    }
}

/** Swift 以回呼回傳一個結果的介面；沒有採用，保留作為 `suspend` 成員失效時的退路 */
public interface ProbeCallbackPlatform {

    /**
     * 開始載入 [key] 的內容
     *
     * @param key 要載入的鍵
     * @param callback 完成時接收結果的物件
     * @return 可以取消的工作
     */
    public fun start(key: String, callback: ProbeCallback): ProbeJob
}

/**
 * 由 Kotlin 建立並交給 Swift，用來回傳一個結果
 *
 * @property onComplete 收到結果時執行
 */
public class ProbeCallback internal constructor(private val onComplete: (String) -> Unit) {

    /**
     * 回傳結果；只能呼叫一次
     *
     * @param value 載入的結果
     */
    public fun complete(value: String) {
        onComplete(value)
    }
}

/** 由 Swift 建立，讓 Kotlin 取消進行中的工作 */
public interface ProbeJob {

    /** 取消工作 */
    public fun cancel()
}
