package com.leoho.buyledger.platform.preferences

import com.leoho.buyledger.shared.capabilities.PreferenceChangeEmitter
import com.leoho.buyledger.shared.capabilities.PreferenceStorage
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.PreferredLanguage

/**
 * 使用者的偏好設定；語言讀寫系統的 App 語言，其他的保存在 App 的檔案
 *
 * 語言不另外保存，否則使用者在系統設定更改之後，兩邊會不一致
 *
 * @property values 語言與 [telemetryConsent] 以外的設定
 * @property telemetryConsent 收集紀錄的選擇
 * @property appLanguage 系統保存的 App 語言
 */
class DevicePreferenceStorage(
    private val values: StoredPreferences,
    private val telemetryConsent: TelemetryConsentFile,
    private val appLanguage: AppLanguageSetting,
) : PreferenceStorage {

    /**
     * 讀取字串
     *
     * @param key 鍵名
     * @return 保存的字串；沒有值時為 `null`，語言一定有值
     */
    override fun string(key: String): String? = when (key) {
        PreferencesCodec.LANGUAGE_KEY -> appLanguage.current().storedValue
        PreferencesCodec.TELEMETRY_CONSENT_KEY -> telemetryConsent.value
        else -> values[key] as? String
    }

    /**
     * 讀取布林值
     *
     * @param key 鍵名
     * @return 保存的布林值；沒有值時為 `false`
     */
    override fun boolean(key: String): Boolean = values[key] as? Boolean ?: false

    /**
     * 讀取浮點數
     *
     * @param key 鍵名
     * @return 保存的浮點數；沒有值時為 0
     */
    override fun double(key: String): Double = values[key] as? Double ?: 0.0

    /**
     * 是否已經保存過值
     *
     * @param key 鍵名
     * @return 有值時為 `true`
     */
    override fun hasValue(key: String): Boolean = when (key) {
        PreferencesCodec.LANGUAGE_KEY -> true
        PreferencesCodec.TELEMETRY_CONSENT_KEY -> telemetryConsent.value != null
        else -> values[key] != null
    }

    /**
     * 保存字串；認不得的語言不寫入
     *
     * @param key 鍵名
     * @param value 要保存的字串
     * @throws java.io.IOException 同意收集紀錄而且寫不進檔案時
     */
    override fun setString(key: String, value: String) {
        when (key) {
            PreferencesCodec.LANGUAGE_KEY ->
                PreferredLanguage.entries.firstOrNull { it.storedValue == value }?.let(appLanguage::change)

            PreferencesCodec.TELEMETRY_CONSENT_KEY -> telemetryConsent.change(value)

            else -> values[key] = value
        }
    }

    /**
     * 保存布林值
     *
     * @param key 鍵名
     * @param value 要保存的布林值
     */
    override fun setBoolean(key: String, value: Boolean) {
        values[key] = value
    }

    /**
     * 保存浮點數
     *
     * @param key 鍵名
     * @param value 要保存的浮點數
     */
    override fun setDouble(key: String, value: Double) {
        values[key] = value
    }

    /**
     * 回報從系統設定更改的語言，直到被取消；其他設定只有 App 自己會更改
     *
     * @param emitter 接收通知的物件
     */
    override suspend fun observeExternalChanges(emitter: PreferenceChangeEmitter) =
        appLanguage.observeExternalChanges(emitter::emit)
}
