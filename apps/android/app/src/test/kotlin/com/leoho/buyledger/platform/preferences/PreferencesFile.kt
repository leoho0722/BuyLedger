package com.leoho.buyledger.platform.preferences

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.PreferenceDataStoreFactory
import androidx.datastore.preferences.core.Preferences
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.emitAll
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.job
import kotlinx.coroutines.withTimeout
import java.io.File
import java.io.IOException
import kotlin.time.Duration
import kotlin.time.Duration.Companion.hours
import kotlin.time.Duration.Companion.seconds

/**
 * App 執行一次期間使用的偏好設定檔；[close] 之後下一次執行才能開啟同一個檔案
 *
 * @param file 偏好設定檔
 * @param valuesWithoutFile 讀不到檔案時代替使用的值，沒有指定時都是預設值
 * @property isReadFailing 是否讓開啟 App 時讀不到檔案，可以在途中改變
 * @property isWriteFailing 是否讓存檔失敗，可以在途中改變
 * @param retryDelay 存檔失敗之後隔多久再試；預設比每個測試都久，測試自己決定什麼時候再存
 */
internal class PreferencesFile(
    file: File,
    valuesWithoutFile: Map<String, Any> = makeDefaultPreferenceValues(),
    @Volatile var isReadFailing: Boolean = false,
    @Volatile var isWriteFailing: Boolean = false,
    retryDelay: Duration = 1.hours,
) {

    /** 這次執行的工作 */
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    /** 正式的保存方式 */
    private val dataStore = PreferenceDataStoreFactory.create(scope = scope) { file }

    /** 依序記下的警告，[awaitWarnings] 等待它改變 */
    private val recordedWarnings = MutableStateFlow<List<String>>(emptyList())

    /** 目前為止記下的警告 */
    val warnings: List<String>
        get() = recordedWarnings.value

    /** 開啟時已經讀完檔案的偏好設定 */
    val preferences = StoredPreferences(
        dataStore = ScriptedDataStore(),
        makeValuesWithoutFile = { valuesWithoutFile },
        scope = scope,
        retryDelay = retryDelay,
        logWarning = { message, _ -> recordedWarnings.update { it + message } },
    )

    /**
     * 等到檔案的內容符合條件
     *
     * @param condition 檔案裡的鍵名與值要符合的條件
     * @return 符合時的內容
     * @throws kotlinx.coroutines.TimeoutCancellationException 在 [TIMEOUT] 之內一直不符合時
     */
    suspend fun awaitSaved(condition: (Map<String, Any>) -> Boolean): Map<String, Any> = withTimeout(TIMEOUT) {
        dataStore.data.map { preferences -> preferences.asMap().mapKeys { it.key.name } }.first(condition)
    }

    /**
     * 等到記下的警告到達指定的數量
     *
     * @param count 從開啟時算起的數量，包含讀不到檔案的警告
     * @throws kotlinx.coroutines.TimeoutCancellationException 在 [TIMEOUT] 之內沒有這麼多警告時
     */
    suspend fun awaitWarnings(count: Int) {
        withTimeout(TIMEOUT) { recordedWarnings.first { it.size >= count } }
    }

    /**
     * 結束這次執行
     *
     * @throws kotlinx.coroutines.TimeoutCancellationException 工作在 [TIMEOUT] 之內沒有結束時
     */
    suspend fun close() {
        withTimeout(TIMEOUT) { scope.coroutineContext.job.cancelAndJoin() }
    }

    /** 依設定失敗，其餘交給 [dataStore] */
    private inner class ScriptedDataStore : DataStore<Preferences> {

        /** 檔案的內容 */
        override val data: Flow<Preferences> = flow {
            if (isReadFailing) throw IOException("讀不到")
            emitAll(dataStore.data)
        }

        /**
         * 更改檔案
         *
         * @param transform 由目前的內容算出新的內容
         * @return 新的內容
         * @throws IOException [isWriteFailing] 時
         */
        override suspend fun updateData(transform: suspend (t: Preferences) -> Preferences): Preferences {
            if (isWriteFailing) throw IOException("空間不足")
            return dataStore.updateData(transform)
        }
    }

    /** 等待背景工作的時限 */
    private companion object {

        /** 正常時很快就完成；沒有存檔時，測試在這段時間之後失敗 */
        val TIMEOUT = 10.seconds
    }
}
