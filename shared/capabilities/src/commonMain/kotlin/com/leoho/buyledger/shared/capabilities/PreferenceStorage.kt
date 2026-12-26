package com.leoho.buyledger.shared.capabilities

import com.leoho.buyledger.shared.coremodel.callPlatform
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.channels.SendChannel
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.buffer
import kotlinx.coroutines.flow.cancellable
import kotlinx.coroutines.flow.channelFlow

/** 接收平台送出的偏好變更通知 */
public interface PreferenceChangeEmitter {

    /** 回報儲存內容可能已經改變；[PreferenceStorage.observeExternalChanges] 返回之前可以從任何執行緒呼叫 */
    public fun emit()
}

/**
 * 平台的鍵值偏好儲存，只讀寫原始值；鍵名、預設值與格式由 [PreferencesCodec] 決定
 *
 * 同步成員可能在任何執行緒呼叫，包含主執行緒，實作不可等待或切換 actor；寫入之後立刻讀取要讀到新的值
 */
public interface PreferenceStorage {

    /**
     * 讀取字串
     *
     * @param key 鍵名
     * @return 保存的字串；沒有值時為 `null`
     */
    public fun string(key: String): String?

    /**
     * 讀取布林值
     *
     * @param key 鍵名
     * @return 保存的布林值；沒有值時為 `false`
     */
    public fun boolean(key: String): Boolean

    /**
     * 讀取浮點數
     *
     * @param key 鍵名
     * @return 保存的浮點數；沒有值時為 0
     */
    public fun double(key: String): Double

    /**
     * 是否已經保存過值
     *
     * @param key 鍵名
     * @return 有值時為 `true`
     */
    public fun hasValue(key: String): Boolean

    /**
     * 保存字串
     *
     * @param key 鍵名
     * @param value 要保存的字串
     */
    public fun setString(key: String, value: String)

    /**
     * 保存布林值
     *
     * @param key 鍵名
     * @param value 要保存的布林值
     */
    public fun setBoolean(key: String, value: Boolean)

    /**
     * 保存浮點數
     *
     * @param key 鍵名
     * @param value 要保存的浮點數
     */
    public fun setDouble(key: String, value: Double)

    /**
     * 持續回報其他程式碼造成的變更，直到被取消
     *
     * 回報自己寫入造成的變更也可以，呼叫端重新讀到相同的值時不會更新
     *
     * @param emitter 接收通知的物件；返回之後不可再呼叫
     */
    public suspend fun observeExternalChanges(emitter: PreferenceChangeEmitter)
}

/**
 * 把平台的偏好變更通知包成串流
 *
 * 來不及處理的通知合併成一個；平台返回或丟出錯誤時串流正常結束
 *
 * @return 開始收集時才呼叫 [PreferenceStorage.observeExternalChanges] 的串流
 */
public fun PreferenceStorage.externalChanges(): Flow<Unit> =
    channelFlow<Unit> {
        val emitter = ChannelPreferenceChangeEmitter(channel)
        callPlatform(onFailure = {}) { observeExternalChanges(emitter) }
    }.buffer(Channel.CONFLATED).cancellable()

/**
 * 把通知寫入通道的 [PreferenceChangeEmitter]
 *
 * @property channel 通知寫入的通道
 */
private class ChannelPreferenceChangeEmitter(private val channel: SendChannel<Unit>) : PreferenceChangeEmitter {

    /** 把通知寫入通道；串流已經結束時丟棄 */
    override fun emit() {
        channel.trySend(Unit)
    }
}
