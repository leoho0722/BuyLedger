package com.leoho.buyledger.shared.capabilities

import com.leoho.buyledger.shared.coremodel.callPlatform
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.channels.SendChannel
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.buffer
import kotlinx.coroutines.flow.cancellable
import kotlinx.coroutines.flow.channelFlow

/** 接收平台回報的環境變化 */
public interface AppEnvironmentEventEmitter {

    /**
     * 回報 App 回到前景或發生跨日、校時、改時區等重大時間變更，收到後要依現在的時間與曆法重新計算
     *
     * [AppEnvironmentEvents.observe] 返回之前可以從任何執行緒呼叫
     */
    public fun environmentChanged()
}

/** 平台回報 App 執行環境變化的能力 */
public interface AppEnvironmentEvents {

    /**
     * 持續回報環境變化，直到被取消或不會再有變化
     *
     * @param emitter 接收變化的物件；返回之後不可再呼叫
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
public fun AppEnvironmentEvents.environmentEvents(): Flow<Unit> = channelFlow<Unit> {
    val emitter = ChannelAppEnvironmentEventEmitter(channel)
    callPlatform(onFailure = {}) { observe(emitter) }
}.buffer(Channel.UNLIMITED).cancellable()

/**
 * 把環境變化寫入通道的 [AppEnvironmentEventEmitter]
 *
 * @property channel 每次變化寫入一個元素的通道
 */
private class ChannelAppEnvironmentEventEmitter(private val channel: SendChannel<Unit>) : AppEnvironmentEventEmitter {

    /** 把一次變化寫入通道；串流已經結束時丟棄 */
    override fun environmentChanged() {
        channel.trySend(Unit)
    }
}
