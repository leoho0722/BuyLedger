package com.leoho.buyledger.shared.capabilities

import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.channels.Channel

/** 由測試控制事件、結束與失敗的環境事件平台 */
internal class FakeAppEnvironmentEvents : AppEnvironmentEvents {

    /** 要送出的事件；`close` 讓觀察返回，帶原因的 `close` 讓它丟出錯誤 */
    val source: Channel<AppEnvironmentEvent> = Channel(Channel.UNLIMITED)

    /** 被訂閱的次數 */
    var observeCount: Int = 0
        private set

    /** 觀察是否收到取消 */
    var isCancelled: Boolean = false
        private set

    /**
     * 送出 [source] 收到的事件
     *
     * @param emitter 接收事件的物件
     * @throws CancellationException 被取消時
     */
    override suspend fun observe(emitter: AppEnvironmentEventEmitter) {
        observeCount += 1
        try {
            for (event in source) {
                emitter.emit(event)
            }
        } catch (error: CancellationException) {
            isCancelled = true
            // 模擬取消之後平台才送出的事件
            emitter.emit(AppEnvironmentEvent.FOREGROUND)
            throw error
        }
    }
}
