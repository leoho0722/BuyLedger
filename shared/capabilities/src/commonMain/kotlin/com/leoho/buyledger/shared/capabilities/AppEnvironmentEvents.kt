package com.leoho.buyledger.shared.capabilities

import com.leoho.buyledger.shared.coremodel.callPlatform
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.channels.SendChannel
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.buffer
import kotlinx.coroutines.flow.cancellable
import kotlinx.coroutines.flow.channelFlow

/** App 執行環境的變化；收到後要依現在的時間與曆法重新計算 */
public enum class AppEnvironmentEvent {

    /** App 回到前景 */
    FOREGROUND,

    /** 系統回報重大時間變更，例如跨日、校時或改時區 */
    SIGNIFICANT_TIME_CHANGE,
}

/** 接收平台送出的環境事件 */
public interface AppEnvironmentEventEmitter {

    /**
     * 送出一個事件；[AppEnvironmentEvents.observe] 返回之前可以從任何執行緒呼叫
     *
     * @param event 發生的事件
     */
    public fun emit(event: AppEnvironmentEvent)
}

/** 平台回報 App 執行環境變化的能力 */
public interface AppEnvironmentEvents {

    /**
     * 持續送出環境事件，直到被取消或不會再有事件
     *
     * @param emitter 接收事件的物件；返回之後不可再呼叫
     */
    public suspend fun observe(emitter: AppEnvironmentEventEmitter)
}

/**
 * 把平台的環境事件包成串流
 *
 * 平台返回或丟出錯誤時串流正常結束
 *
 * @return 開始收集時才呼叫 [AppEnvironmentEvents.observe] 的串流
 */
public fun AppEnvironmentEvents.environmentEvents(): Flow<AppEnvironmentEvent> =
    channelFlow<AppEnvironmentEvent> {
        val emitter = ChannelAppEnvironmentEventEmitter(channel)
        callPlatform(onFailure = {}) { observe(emitter) }
    }.buffer(Channel.UNLIMITED).cancellable()

/**
 * 把事件寫入通道的 [AppEnvironmentEventEmitter]
 *
 * @property channel 事件寫入的通道
 */
private class ChannelAppEnvironmentEventEmitter(
    private val channel: SendChannel<AppEnvironmentEvent>,
) : AppEnvironmentEventEmitter {

    /**
     * 把事件寫入通道；串流已經結束時丟棄
     *
     * @param event 發生的事件
     */
    override fun emit(event: AppEnvironmentEvent) {
        channel.trySend(event)
    }
}
