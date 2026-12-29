package com.leoho.buyledger.platform.preferences

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.MutablePreferences
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.doublePreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeoutOrNull
import java.io.IOException
import kotlin.time.Duration
import kotlin.time.Duration.Companion.seconds

/**
 * 保存在檔案裡的鍵值；讀寫的是記憶體裡的一份，更改之後在背景存檔，可以從任何執行緒呼叫
 *
 * 共用模組讀寫偏好時不能等待，DataStore 只有非同步的介面，所以建立時就等待讀完整份檔案
 *
 * 不可以先用預設值再更新：已經啟用 App 鎖定時，第一個畫面會露出帳本
 *
 * 讀不到檔案時使用 `makeValuesWithoutFile` 的內容，之後只存檔更改過的鍵，檔案裡的其他設定不變
 *
 * @property dataStore 保存的檔案
 * @param makeValuesWithoutFile 建立每個鍵代替使用的值，只在讀不到檔案時呼叫
 * @param scope 存檔的工作，和行程同壽命
 * @property retryDelay 存檔失敗之後，隔多久再試一次
 * @property logWarning 記下讀取與存檔的失敗
 */
class StoredPreferences(
    private val dataStore: DataStore<Preferences>,
    makeValuesWithoutFile: () -> Map<String, Any>,
    scope: CoroutineScope,
    private val retryDelay: Duration = 30.seconds,
    private val logWarning: (String, IOException) -> Unit,
) {

    /** 還沒更改過的鍵使用的值；讀得到檔案時是空的 */
    private val fallbackValues: Map<String, Any>

    /** 從檔案讀到與更改過的內容，值是 `String`、`Boolean` 或 `Double` */
    private val values: MutableStateFlow<Map<String, Any>>

    init {
        val savedValues = runBlocking { readFile() }
        fallbackValues = if (savedValues == null) makeValuesWithoutFile() else emptyMap()
        values = MutableStateFlow(savedValues.orEmpty())
        scope.launch { saveChanges(savedValues.orEmpty()) }
    }

    /**
     * 讀取一個值
     *
     * @param key 鍵名
     * @return 最近一次寫入的值，包含還沒存檔的；讀不到檔案時是代替使用的值，沒有值時為 `null`
     */
    operator fun get(key: String): Any? = values.value[key] ?: fallbackValues[key]

    /**
     * 更改一個值，立刻就讀得到；和目前相同時不算更改
     *
     * 共用模組每次都寫入全部的鍵；讀不到檔案時，沒有更改的鍵寫入的是代替使用的值，存檔會蓋掉原本保存的設定
     *
     * @param key 鍵名
     * @param value 新的值，只能是 `String`、`Boolean` 或 `Double`
     */
    operator fun set(key: String, value: Any) {
        values.update { if (value == (it[key] ?: fallbackValues[key])) it else it + (key to value) }
    }

    /**
     * 讀出整份檔案
     *
     * @return 已經保存的內容；讀不到時為 `null`
     */
    private suspend fun readFile(): Map<String, Any>? = try {
        dataStore.data
            .first()
            .asMap()
            .mapKeys { (key, _) -> key.name }
    } catch (error: IOException) {
        logWarning("讀不到偏好設定，先使用代替的值", error)
        null
    }

    /**
     * 每次更改之後存檔，直到被取消
     *
     * 只寫入和上次存檔不同的鍵。存不進去時隔一段時間再試，否則使用者開啟的 App 鎖定下次啟動會變回關閉；
     * 等待途中又有更改時立刻一起寫入。寫入途中的更改等寫完再處理，才知道檔案裡是哪一份內容
     *
     * @param initialValues 從檔案讀到的內容；讀不到時是空的
     */
    private suspend fun saveChanges(initialValues: Map<String, Any>) {
        var savedValues = initialValues
        values.collect {
            while (true) {
                val currentValues = values.value
                val changes = currentValues.filter { (key, value) -> savedValues[key] != value }
                if (changes.isEmpty()) break
                try {
                    dataStore.edit { preferences -> changes.forEach { (key, value) -> preferences.put(key, value) } }
                    savedValues = currentValues
                } catch (error: IOException) {
                    logWarning("偏好設定沒有存檔", error)
                    withTimeoutOrNull(retryDelay) { values.first { it != currentValues } }
                }
            }
        }
    }

    /**
     * 依值的型別寫入
     *
     * @receiver 要寫入檔案的內容
     * @param key 鍵名
     * @param value 新的值
     * @throws IllegalArgumentException 不是支援的型別時
     */
    private fun MutablePreferences.put(key: String, value: Any) = when (value) {
        is String -> this[stringPreferencesKey(key)] = value
        is Boolean -> this[booleanPreferencesKey(key)] = value
        is Double -> this[doublePreferencesKey(key)] = value
        else -> throw IllegalArgumentException("偏好設定不支援 ${value::class}")
    }
}
