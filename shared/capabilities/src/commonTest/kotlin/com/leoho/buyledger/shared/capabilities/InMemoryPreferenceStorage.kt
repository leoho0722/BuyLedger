package com.leoho.buyledger.shared.capabilities

import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.channels.Channel

/**
 * 以記憶體保存偏好的平台儲存替身
 *
 * @param initialValues 建立時已經保存的內容
 */
internal class InMemoryPreferenceStorage(initialValues: Map<String, Any> = emptyMap()) : PreferenceStorage {

    /** 目前保存的內容 */
    val values: MutableMap<String, Any> = initialValues.toMutableMap()

    /** 外部變更的通知；`close` 讓觀察返回，帶原因的 `close` 讓它丟出錯誤 */
    val externalSignals: Channel<Unit> = Channel(Channel.UNLIMITED)

    /** 依讀取順序記下被讀取內容的鍵 */
    val readKeys: MutableList<String> = mutableListOf()

    /** 觀察是否收到取消 */
    var isObservationCancelled: Boolean = false
        private set

    /** 下一次讀取布林值時執行一次，用來在讀取途中改變內容 */
    var onNextBooleanRead: (() -> Unit)? = null

    /**
     * 讀取字串
     *
     * @param key 鍵名
     * @return 保存的字串；沒有時為 `null`
     */
    override fun string(key: String): String? {
        readKeys += key
        return values[key] as? String
    }

    /**
     * 讀取布林值，讀取前先執行 [onNextBooleanRead]
     *
     * @param key 鍵名
     * @return 保存的布林值；沒有時為 `false`
     */
    override fun boolean(key: String): Boolean {
        val hook = onNextBooleanRead
        onNextBooleanRead = null
        hook?.invoke()
        readKeys += key
        return values[key] as? Boolean ?: false
    }

    /**
     * 讀取浮點數
     *
     * @param key 鍵名
     * @return 保存的浮點數；沒有時為 0
     */
    override fun double(key: String): Double {
        readKeys += key
        return values[key] as? Double ?: 0.0
    }

    /**
     * 是否有值
     *
     * @param key 鍵名
     * @return 有值時為 `true`
     */
    override fun hasValue(key: String): Boolean = key in values

    /**
     * 保存字串
     *
     * @param key 鍵名
     * @param value 字串
     */
    override fun setString(key: String, value: String) {
        values[key] = value
    }

    /**
     * 保存布林值
     *
     * @param key 鍵名
     * @param value 布林值
     */
    override fun setBoolean(key: String, value: Boolean) {
        values[key] = value
    }

    /**
     * 保存浮點數
     *
     * @param key 鍵名
     * @param value 浮點數
     */
    override fun setDouble(key: String, value: Double) {
        values[key] = value
    }

    /**
     * 每收到一個 [externalSignals] 就回報一次
     *
     * @param emitter 接收通知的物件
     * @throws CancellationException 被取消時
     */
    override suspend fun observeExternalChanges(emitter: PreferenceChangeEmitter) {
        try {
            for (signal in externalSignals) {
                emitter.emit()
            }
        } catch (error: CancellationException) {
            isObservationCancelled = true
            // 模擬取消之後平台才送出的通知
            emitter.emit()
            throw error
        }
    }
}
