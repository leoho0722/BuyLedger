package com.leoho.buyledger.platform.preferences

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import com.leoho.buyledger.shared.capabilities.Preferences
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.job
import kotlinx.coroutines.runBlocking
import java.io.File
import java.io.IOException
import kotlin.io.path.createTempDirectory
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import androidx.datastore.preferences.core.Preferences as FileContent

/** 測試偏好設定檔毀損時恢復成預設值並留下紀錄 */
class UserPreferencesFileTest {

    /** 這個測試自己的目錄 */
    private val directory: File = createTempDirectory("user-preferences").toFile()

    /** 偏好設定檔 */
    private val file = File(directory, "user.preferences_pb")

    /** 重設過的紀錄 */
    private val resetRecord = File(directory, "settings-reset")

    /** 恢復權限並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        directory.setWritable(true)
        directory.deleteRecursively()
    }

    // spectra-scenario: android-app / Launching with a damaged preferences file
    /** 驗證內容毀損時讀到預設值，App 鎖定因此關閉，語言與收集紀錄的選擇不變，並留下紀錄；之後的更改照常存檔 */
    @Test
    fun open_內容毀損_恢復成預設值並留下紀錄(): Unit = runBlocking {
        // Given
        launchOnce { dataStore -> dataStore.edit { it[isLockedKey] = true } }
        file.writeBytes(damagedContent)
        val telemetryConsent = makeTelemetryConsent()
        telemetryConsent.change(TelemetryConsent.DENIED.storedValue)

        // When
        val stored = launchOnce { dataStore ->
            val storage = makeStorage(dataStore, telemetryConsent, FakeAppLanguage(PreferredLanguage.ENGLISH))
            PreferencesCodec(storage).read().also { dataStore.edit { it[isLockedKey] = true } }
        }
        val saved = launchOnce { it.data.first()[isLockedKey] }

        // Then
        val expected = Preferences.defaults.copy(
            language = PreferredLanguage.ENGLISH,
            telemetryConsent = TelemetryConsent.DENIED,
        )
        assertEquals(expected, stored)
        assertFalse(stored.isBiometricUnlockEnabled)
        assertTrue(resetRecord.exists())
        assertEquals(true, saved)
    }

    /** 驗證看過說明之後的另一次執行又毀損時，再留一次紀錄 */
    @Test
    fun open_看過說明之後又毀損_再留一次紀錄(): Unit = runBlocking {
        // Given
        file.writeBytes(damagedContent)
        launchOnce { it.data.first() }
        assertTrue(resetRecord.delete(), "第一次重設沒有留下紀錄")
        file.writeBytes(damagedContent)

        // When
        val values = launchOnce { it.data.first().asMap() }

        // Then
        assertEquals(emptyMap(), values)
        assertTrue(resetRecord.exists())
    }

    /** 驗證檔案完好或還沒建立時不留紀錄 */
    @Test
    fun open_檔案完好或不存在_不留紀錄(): Unit = runBlocking {
        // When
        launchOnce { dataStore -> dataStore.edit { it[isLockedKey] = true } }
        val saved = launchOnce { it.data.first()[isLockedKey] }

        // Then
        assertEquals(true, saved)
        assertFalse(resetRecord.exists())
    }

    // spectra-scenario: android-app / The preferences file cannot be read this time
    /** 驗證檔案沒有毀損但讀不到時，讀取失敗而內容不變，也不留紀錄 */
    @Test
    fun open_檔案讀不到_內容不變而且不留紀錄(): Unit = runBlocking {
        // Given
        launchOnce { dataStore -> dataStore.edit { it[isLockedKey] = true } }
        val original = file.readBytes()
        assertTrue(file.setReadable(false))

        // When
        launchOnce { dataStore -> assertFailsWith<IOException> { dataStore.data.first() } }

        // Then
        assertTrue(file.setReadable(true))
        assertContentEquals(original, file.readBytes())
        assertFalse(resetRecord.exists())
    }

    // spectra-scenario: android-app / The app lock when the preferences file cannot be read
    /** 驗證檔案讀不到時，裝置能驗證就鎖定、不能驗證就不鎖定；再寫入相同的整份設定，檔案裡的 App 鎖定不變 */
    @Test
    fun open_檔案讀不到_裝置能驗證時才鎖定而且不存檔(): Unit = runBlocking {
        for (canAuthenticate in listOf(true, false)) {
            // Given
            launchOnce { dataStore ->
                dataStore.edit {
                    it.clear()
                    it[isLockedKey] = !canAuthenticate
                }
            }
            assertTrue(file.setReadable(false))

            // When
            val stored = launchOnce { dataStore ->
                val storage = makeStorage(dataStore, canAuthenticate = canAuthenticate)
                PreferencesCodec(storage).read().also {
                    assertTrue(file.setReadable(true))
                    PreferencesCodec(storage).write(it.copy(isAiSummaryEnabled = true))
                    dataStore.data.first { content -> content[isAiSummaryEnabledKey] == true }
                }
            }
            val savedLock = launchOnce { it.data.first()[isLockedKey] }

            // Then
            val expected = Preferences.defaults.copy(isBiometricUnlockEnabled = canAuthenticate)
            assertEquals(expected, stored.copy(language = expected.language))
            assertEquals(!canAuthenticate, savedLock)
            assertFalse(resetRecord.exists())
        }
    }

    // spectra-scenario: android-app / The reset cannot be recorded
    /** 驗證紀錄寫不進去時不換掉毀損的內容，能驗證的裝置這次先鎖定，下次開啟才能再試並說明 */
    @Test
    fun open_紀錄寫不進去_不換掉毀損的內容(): Unit = runBlocking {
        // Given
        file.writeBytes(damagedContent)
        assertTrue(directory.setWritable(false))

        // When
        val isLocked = launchOnce { dataStore ->
            PreferencesCodec(makeStorage(dataStore, canAuthenticate = true)).read().isBiometricUnlockEnabled
        }
        val content = file.readBytes()
        assertTrue(directory.setWritable(true))
        val valuesAfterRetrying = launchOnce { it.data.first().asMap() }

        // Then
        assertTrue(isLocked)
        assertContentEquals(damagedContent, content)
        assertEquals(emptyMap(), valuesAfterRetrying)
        assertTrue(resetRecord.exists())
    }

    // spectra-scenario: android-app / The settings are reset but the empty content cannot be stored
    /** 驗證空的內容第一次寫不進去時這次就不鎖定，和說明相同；使用者看過說明之後才存檔成功時，不再留一次紀錄 */
    @Test
    fun open_看過說明之後才換掉內容_不再留紀錄(): Unit = runBlocking {
        // Given
        file.writeBytes(damagedContent)

        // When
        launchOnce { dataStore ->
            // DataStore 先寫入這個暫存檔；同名的目錄讓第一次寫入失敗
            val temporaryFile = File("${file.absolutePath}.tmp")
            assertTrue(File(temporaryFile, "child").mkdirs())
            assertFailsWith<IOException> { dataStore.data.first() }
            assertFalse(PreferencesCodec(makeStorage(dataStore)).read().isBiometricUnlockEnabled)
            assertTrue(resetRecord.delete(), "第一次重設沒有留下紀錄")
            assertTrue(temporaryFile.deleteRecursively())
            dataStore.edit { it[isLockedKey] = true }
        }
        val saved = launchOnce { it.data.first()[isLockedKey] }

        // Then
        assertEquals(true, saved)
        assertFalse(resetRecord.exists())
    }

    /**
     * 執行 App 一次：開啟檔案、執行 [body]，再結束，下一次才能開啟同一個檔案
     *
     * @param body 這次執行要做的事，接收者是和行程同壽命的工作
     * @return [body] 的結果
     */
    private suspend fun <T> launchOnce(body: suspend CoroutineScope.(DataStore<FileContent>) -> T): T {
        val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
        return try {
            scope.body(openUserPreferences(file, resetRecord, scope))
        } finally {
            scope.coroutineContext.job.cancelAndJoin()
        }
    }

    /**
     * 建立收集紀錄的選擇；和偏好設定不同檔案
     *
     * @return 還沒選擇過的紀錄
     */
    private fun makeTelemetryConsent() = TelemetryConsentFile(File(directory, "telemetry-consent")) { _, _ -> }

    /**
     * 以和 App 相同的方式讀取偏好設定
     *
     * @receiver 和行程同壽命的工作
     * @param dataStore 偏好設定檔
     * @param telemetryConsent 收集紀錄的選擇
     * @param appLanguage App 使用的語言
     * @param canAuthenticate 裝置能不能驗證是使用者本人
     * @return 已經讀完檔案的偏好設定
     */
    private fun CoroutineScope.makeStorage(
        dataStore: DataStore<FileContent>,
        telemetryConsent: TelemetryConsentFile = makeTelemetryConsent(),
        appLanguage: FakeAppLanguage = FakeAppLanguage(),
        canAuthenticate: Boolean = true,
    ) = DevicePreferenceStorage(
        values = StoredPreferences(
            dataStore = dataStore,
            makeValuesWithoutFile = { makePreferenceValuesWithoutFile(resetRecord) { canAuthenticate } },
            scope = this,
            logWarning = { _, _ -> },
        ),
        telemetryConsent = telemetryConsent,
        appLanguage = appLanguage,
    )

    /** 測試共用的內容 */
    private companion object {

        /** 不是偏好設定的格式，無法解讀 */
        val damagedContent = ByteArray(64) { 0xFF.toByte() }

        /** App 鎖定的鍵 */
        val isLockedKey = booleanPreferencesKey(PreferencesCodec.BIOMETRIC_UNLOCK_KEY)

        /** AI 摘要的鍵 */
        val isAiSummaryEnabledKey = booleanPreferencesKey(PreferencesCodec.AI_SUMMARY_ENABLED_KEY)
    }
}
