package com.leoho.buyledger.shared.presentation.settings

import com.leoho.buyledger.shared.capabilities.PreferenceChangeEmitter
import com.leoho.buyledger.shared.capabilities.PreferenceStorage
import kotlinx.coroutines.channels.Channel

/** 以記憶體保存設定，記下讀取與寫入，並由測試通知外部變更 */
internal class FakePreferenceStorage : PreferenceStorage {

    /** 目前保存的內容 */
    val values = mutableMapOf<String, Any>()

    /** 還沒交給觀察者的變更通知 */
    private val changes = Channel<Unit>(Channel.UNLIMITED)

    /** 讀過值的鍵名，依讀取順序 */
    val readKeys = mutableListOf<String>()

    /** 依寫入順序排列的鍵與值 */
    val writes = mutableListOf<Pair<String, Any>>()

    /** 接下來要丟出例外的寫入次數 */
    var failingWriteCount = 0

    /** 通知內容已經被其他程式碼改變 */
    fun notifyExternalChange() {
        changes.trySend(Unit)
    }

    /**
     * 讀取字串
     *
     * @param key 鍵名
     * @return 保存的字串；沒有時為 `null`
     */
    override fun string(key: String): String? = values[key.also { readKeys += it }] as? String

    /**
     * 讀取布林值
     *
     * @param key 鍵名
     * @return 保存的布林值；沒有時為 `false`
     */
    override fun boolean(key: String): Boolean = values[key.also { readKeys += it }] as? Boolean ?: false

    /**
     * 讀取浮點數
     *
     * @param key 鍵名
     * @return 保存的浮點數；沒有時為 0
     */
    override fun double(key: String): Double = values[key.also { readKeys += it }] as? Double ?: 0.0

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
        write(key, value)
    }

    /**
     * 保存布林值
     *
     * @param key 鍵名
     * @param value 布林值
     */
    override fun setBoolean(key: String, value: Boolean) {
        write(key, value)
    }

    /**
     * 保存浮點數
     *
     * @param key 鍵名
     * @param value 浮點數
     */
    override fun setDouble(key: String, value: Double) {
        write(key, value)
    }

    /**
     * 每次 [notifyExternalChange] 回報一次，直到被取消
     *
     * @param emitter 接收通知的物件
     */
    override suspend fun observeExternalChanges(emitter: PreferenceChangeEmitter) {
        for (change in changes) emitter.emit()
    }

    /**
     * 保存並記下一次寫入
     *
     * @param key 鍵名
     * @param value 保存的值
     * @throws IllegalStateException [failingWriteCount] 大於 0 時
     */
    private fun write(key: String, value: Any) {
        if (failingWriteCount > 0) {
            failingWriteCount -= 1
            error("寫入失敗")
        }
        values[key] = value
        writes.add(key to value)
    }
}
