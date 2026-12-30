package com.leoho.buyledger.platform.preferences

import com.leoho.buyledger.shared.capabilities.PreferenceChangeEmitter
import com.leoho.buyledger.shared.capabilities.PreferenceStorage
import com.leoho.buyledger.shared.capabilities.Preferences
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import kotlinx.coroutines.awaitCancellation
import java.io.File

/**
 * 每一項設定都是預設值時保存的內容；由共用模組寫出，不在這裡另外列出鍵名與預設值
 *
 * @return 鍵名與值；語言由系統保存，不在其中
 */
fun makeDefaultPreferenceValues(): Map<String, Any> {
    val storage = InMemoryPreferenceStorage()
    PreferencesCodec(storage).write(Preferences.defaults)
    return storage.values - PreferencesCodec.LANGUAGE_KEY
}

/**
 * 讀不到偏好設定檔時代替使用的內容：除了 App 鎖定，都是預設值
 *
 * 這時不知道使用者有沒有開啟 App 鎖定。裝置能驗證時當作已經開啟，否則帳本沒有上鎖，使用者也不會知道；
 * 不能驗證時當作關閉，否則沒有開啟過的使用者會打不開帳本
 *
 * 已經留下重設的紀錄時也當作關閉：設定會恢復成預設值，這時鎖定的話，說明不會寫 App 鎖定已經關閉
 *
 * @param resetRecord 重設過的紀錄
 * @param canAuthenticate 查詢裝置目前能不能驗證是使用者本人
 * @return 鍵名與值；語言由系統保存，不在其中
 */
internal fun makePreferenceValuesWithoutFile(resetRecord: File, canAuthenticate: () -> Boolean): Map<String, Any> =
    makeDefaultPreferenceValues() +
        (PreferencesCodec.BIOMETRIC_UNLOCK_KEY to (!resetRecord.exists() && canAuthenticate()))

/** 只存在記憶體的偏好設定，用來取得共用模組寫入的內容 */
private class InMemoryPreferenceStorage : PreferenceStorage {

    /** 寫入的鍵名與值 */
    val values = mutableMapOf<String, Any>()

    /**
     * 讀取字串
     *
     * @param key 鍵名
     * @return 寫入的字串；沒有值時為 `null`
     */
    override fun string(key: String): String? = values[key] as? String

    /**
     * 讀取布林值
     *
     * @param key 鍵名
     * @return 寫入的布林值；沒有值時為 `false`
     */
    override fun boolean(key: String): Boolean = values[key] as? Boolean ?: false

    /**
     * 讀取浮點數
     *
     * @param key 鍵名
     * @return 寫入的浮點數；沒有值時為 0
     */
    override fun double(key: String): Double = values[key] as? Double ?: 0.0

    /**
     * 是否已經寫入過值
     *
     * @param key 鍵名
     * @return 有值時為 `true`
     */
    override fun hasValue(key: String): Boolean = key in values

    /**
     * 寫入字串
     *
     * @param key 鍵名
     * @param value 字串
     */
    override fun setString(key: String, value: String) {
        values[key] = value
    }

    /**
     * 寫入布林值
     *
     * @param key 鍵名
     * @param value 布林值
     */
    override fun setBoolean(key: String, value: Boolean) {
        values[key] = value
    }

    /**
     * 寫入浮點數
     *
     * @param key 鍵名
     * @param value 浮點數
     */
    override fun setDouble(key: String, value: Double) {
        values[key] = value
    }

    /**
     * 等到被取消；沒有其他程式碼會更改內容
     *
     * @param emitter 不使用
     */
    override suspend fun observeExternalChanges(emitter: PreferenceChangeEmitter) = awaitCancellation()
}
