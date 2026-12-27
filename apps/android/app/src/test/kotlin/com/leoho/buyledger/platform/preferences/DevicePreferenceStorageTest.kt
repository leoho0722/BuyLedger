package com.leoho.buyledger.platform.preferences

import com.leoho.buyledger.shared.capabilities.AiSummaryProviderOption
import com.leoho.buyledger.shared.capabilities.PreferenceChangeEmitter
import com.leoho.buyledger.shared.capabilities.Preferences
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import java.io.File
import java.io.IOException
import kotlin.io.path.createTempDirectory
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking

/** 測試語言由系統保存，收集紀錄的選擇有自己的檔案，其他偏好設定在同一個檔案 */
class DevicePreferenceStorageTest {

    /** 這個測試自己的目錄 */
    private val directory: File = createTempDirectory("preference-storage").toFile()

    /** 偏好設定檔的位置 */
    private val location = File(directory, "user.preferences_pb")

    /** 收集紀錄的選擇 */
    private val telemetryConsent = TelemetryConsentFile(File(directory, "telemetry-consent")) { _, _ -> }

    /** 第一次執行的偏好設定檔 */
    private val file = PreferencesFile(location)

    /** 共用模組觀察外部變更的工作 */
    private val repositoryScope = CoroutineScope(Dispatchers.Default)

    /** 刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        repositoryScope.cancel()
        runBlocking { file.close() }
        directory.deleteRecursively()
    }

    // spectra-scenario: android-app / Changing the app language
    /** 驗證保存整份偏好時，語言交給系統，收集紀錄的選擇寫入自己的檔案，其他設定的檔案沒有這兩項 */
    @Test
    fun write_整份偏好_語言與收集的選擇不在設定檔(): Unit = runBlocking {
        // Given
        val appLanguage = FakeAppLanguage()
        val storage = DevicePreferenceStorage(file.preferences, telemetryConsent, appLanguage)
        val preferences = Preferences.defaults.copy(
            language = PreferredLanguage.ENGLISH,
            defaultCurrencyCode = "JPY",
            telemetryConsent = TelemetryConsent.GRANTED,
        )

        // When
        PreferencesCodec.write(preferences, storage)
        val saved = file.awaitSaved { PreferencesCodec.BIOMETRIC_UNLOCK_KEY in it }

        // Then
        assertEquals(PreferredLanguage.ENGLISH, appLanguage.current())
        assertEquals(TelemetryConsent.GRANTED.storedValue, telemetryConsent.value)
        assertEquals(preferences, PreferencesCodec.read(storage))
        assertEquals("JPY", saved[PreferencesCodec.DEFAULT_CURRENCY_KEY])
        assertEquals(false, PreferencesCodec.LANGUAGE_KEY in saved)
        assertEquals(false, PreferencesCodec.TELEMETRY_CONSENT_KEY in saved)
    }

    /** 驗證使用者在系統設定更改語言時通知共用模組，收到時讀到的是新的語言 */
    @Test
    fun observeExternalChanges_在系統設定更改語言_通知時已經是新的語言(): Unit = runBlocking {
        // Given
        val appLanguage = FakeAppLanguage()
        val storage = DevicePreferenceStorage(file.preferences, telemetryConsent, appLanguage)
        val languages = mutableListOf<PreferredLanguage>()
        val emitter = object : PreferenceChangeEmitter {
            override fun emit() {
                languages += PreferencesCodec.read(storage).language
            }
        }
        val observation = launch(Dispatchers.Unconfined) { storage.observeExternalChanges(emitter) }

        // When
        appLanguage.changeInSystemSettings(PreferredLanguage.ENGLISH)
        observation.cancel()

        // Then
        assertEquals(listOf(PreferredLanguage.ENGLISH), languages)
    }

    /** 驗證開啟時讀不到檔案的話，只改 AI 摘要時立刻讀得到，檔案裡的 App 鎖定、目標、幣別與模型都不變 */
    @Test
    fun update_開啟時讀不到檔案_檔案只有更改的設定不同(): Unit = runBlocking {
        // Given
        saveInFirstLaunch(savedValues)
        val secondLaunch = PreferencesFile(location, isReadFailing = true)
        val repository = makeRepository(secondLaunch)

        // When
        val updated = repository.update { it.copy(isAiSummaryEnabled = true) }
        val saved = secondLaunch.awaitSaved { it[PreferencesCodec.AI_SUMMARY_ENABLED_KEY] == true }
        secondLaunch.close()

        // Then
        assertEquals(Preferences.defaults.copy(isAiSummaryEnabled = true), updated)
        assertEquals(savedValues + (PreferencesCodec.AI_SUMMARY_ENABLED_KEY to true), saved)
    }

    /** 驗證開啟時讀不到檔案的話，改過又改回預設值的設定也會存檔；第一次更改沒有存檔，兩次更改之間檔案沒有變化 */
    @Test
    fun update_開啟時讀不到檔案而且改回預設值_檔案是改回的值(): Unit = runBlocking {
        // Given
        saveInFirstLaunch(savedValues)
        val secondLaunch = PreferencesFile(location, isReadFailing = true, isWriteFailing = true)
        val repository = makeRepository(secondLaunch)
        repository.update { it.copy(monthlyProfitGoalTwd = "50000") }
        // 讀不到檔案與沒有存檔各一個
        secondLaunch.awaitWarnings(count = 2)
        secondLaunch.isWriteFailing = false

        // When
        repository.update { it.copy(monthlyProfitGoalTwd = Preferences.defaults.monthlyProfitGoalTwd) }
        val saved = secondLaunch.awaitSaved { it != savedValues }
        secondLaunch.close()

        // Then
        assertEquals(savedValues + (PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY to 80_000.0), saved)
    }

    // spectra-scenario: telemetry-transparency / A choice that was not saved is asked again
    /** 驗證同意寫不進檔案時，共用模組的更改失敗，讀到的仍是還沒選擇，同意頁因此再問一次；其他設定不受影響 */
    @Test
    fun update_同意寫不進檔案_更改失敗而且仍是還沒選擇(): Unit = runBlocking {
        // Given
        val repository = makeRepository(file)
        repository.update { it.copy(defaultCurrencyCode = "JPY") }
        // 新的內容先寫進暫存檔，同名的目錄讓它開不起來
        assertEquals(true, File(directory, "telemetry-consent.tmp/child").mkdirs())

        // When
        assertFailsWith<IOException> { repository.update { it.copy(telemetryConsent = TelemetryConsent.GRANTED) } }

        // Then
        assertEquals(TelemetryConsent.UNDECIDED, repository.current().telemetryConsent)
        assertEquals("JPY", repository.current().defaultCurrencyCode)
    }

    /**
     * 執行 App 一次，把設定存進檔案
     *
     * @param values 鍵名與值
     */
    private suspend fun saveInFirstLaunch(values: Map<String, Any>) {
        values.forEach { (key, value) -> file.preferences[key] = value }
        file.awaitSaved { it == values }
        file.close()
    }

    /**
     * 建立共用模組讀寫偏好的入口，和 App 一樣經過 [DevicePreferenceStorage]
     *
     * @param launch 這次執行的偏好設定檔
     * @return 已經讀過一次偏好的入口
     */
    private fun makeRepository(launch: PreferencesFile) =
        PreferencesRepository(
            DevicePreferenceStorage(launch.preferences, telemetryConsent, FakeAppLanguage()),
            repositoryScope,
        )

    /** 檔案原本的內容 */
    private companion object {

        /** 除了只有一種的供應商與測試要更改的 AI 摘要，每一項都和預設值不同 */
        val savedValues: Map<String, Any> = mapOf(
            PreferencesCodec.DEFAULT_CURRENCY_KEY to "JPY",
            PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY to 120_000.0,
            PreferencesCodec.AI_SUMMARY_ENABLED_KEY to false,
            PreferencesCodec.AI_SUMMARY_PROVIDER_KEY to AiSummaryProviderOption.ANTHROPIC.id,
            PreferencesCodec.AI_SUMMARY_MODEL_KEY to "claude-haiku-5-5",
            PreferencesCodec.BIOMETRIC_UNLOCK_KEY to true,
        )
    }
}
