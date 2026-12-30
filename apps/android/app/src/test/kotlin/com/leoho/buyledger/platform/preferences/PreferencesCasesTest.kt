package com.leoho.buyledger.platform.preferences

import com.leoho.buyledger.shared.capabilities.AiModelSelection
import com.leoho.buyledger.shared.capabilities.Preferences
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.io.File
import kotlin.io.path.createTempDirectory
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * 以 iOS 錄製的案例表測試 Android 保存的偏好設定
 *
 * 語言由系統保存，不在檔案裡：案例的語言先交給替身。沒有保存過或認不得時，iOS 使用正體中文，
 * Android 使用系統給出的語言，替身在這時是正體中文
 */
class PreferencesCasesTest {

    /** 這個測試自己的目錄 */
    private val directory: File = createTempDirectory("preferences-cases").toFile()

    /** 刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        directory.deleteRecursively()
    }

    // spectra-scenario: android-app / A preference that was never written
    /** 驗證每個案例讀出的偏好與寫入檔案的內容都和 iOS 相同，寫入之後重新開啟 App 才讀取 */
    @Test
    fun storage_錄製的每個案例_和iOS的結果相同(): Unit = runBlocking {
        // Given
        val cases = Json.decodeFromString<CaseTable>(tableFile.readText()).cases

        // When
        val differences = cases.mapIndexedNotNull { index, case ->
            val expected = case.expected.withRepresentableGoal()
            val actual = run(case.input, File(directory, "$index.preferences_pb"))
            if (expected == actual) null else "${case.name}：預期 $expected，實際 $actual"
        }

        // Then
        assertTrue(cases.isNotEmpty(), "案例表是空的")
        assertEquals(emptyList(), differences)
    }

    /**
     * 執行一個案例
     *
     * @param input 案例的輸入
     * @param file 這個案例的偏好設定檔
     * @return 讀到的偏好與檔案的內容
     */
    private suspend fun run(input: CaseInput, file: File): CaseOutput {
        val appLanguage = FakeAppLanguage(
            findLanguage(input.stored.strings[PreferencesCodec.LANGUAGE_KEY]) ?: Preferences.defaults.language,
        )
        val telemetryConsentFile = File("${file.path}.telemetry-consent")
        input.stored.strings[PreferencesCodec.TELEMETRY_CONSENT_KEY]
            ?.let { openTelemetryConsent(telemetryConsentFile).change(it) }
        val stored = input.stored.valuesInFile()
        PreferencesFile(file).use { launch ->
            stored.forEach { (key, value) -> launch.preferences[key] = value }
            launch.awaitSaved { it == stored }
        }
        if (input.operation == CaseOperation.WRITE) {
            val preferences = checkNotNull(input.preferences) { "寫入的案例沒有偏好" }.toPreferences()
            PreferencesFile(file).use { launch ->
                val telemetryConsent = openTelemetryConsent(telemetryConsentFile)
                val storage = DevicePreferenceStorage(launch.preferences, telemetryConsent, appLanguage)
                PreferencesCodec(storage).write(preferences)
                launch.awaitSaved { saved -> fileKeys.all { saved[it] == launch.preferences[it] } }
            }
        }
        return PreferencesFile(file).use { launch ->
            val telemetryConsent = openTelemetryConsent(telemetryConsentFile)
            val storage = DevicePreferenceStorage(launch.preferences, telemetryConsent, appLanguage)
            val preferences = PreferencesCodec(storage).read()
            val savedConsent = telemetryConsent.value?.let { mapOf(PreferencesCodec.TELEMETRY_CONSENT_KEY to it) }
            val saved = launch.awaitSaved { true } + savedConsent.orEmpty()
            CaseOutput(
                preferences = preferences.toCase(),
                stored = if (input.operation == CaseOperation.READ) null else saved.toCase(appLanguage.current()),
            )
        }
    }

    /**
     * 執行一段工作之後結束這次執行
     *
     * @param R 結果的型別
     * @receiver 執行 App 一次
     * @param block 這次執行期間的工作
     * @return [block] 的結果
     */
    private suspend fun <R> PreferencesFile.use(block: suspend (PreferencesFile) -> R): R = try {
        block(this)
    } finally {
        close()
    }

    /**
     * 開啟收集紀錄的選擇，等於重新執行 App
     *
     * @param file 保存選擇的檔案
     * @return 已經讀過檔案的選擇
     */
    private fun openTelemetryConsent(file: File) =
        TelemetryConsentFile(file) { message, error -> throw AssertionError(message, error) }

    /** 案例表的位置與檔案的鍵名 */
    private companion object {

        /** 案例表；單元測試的工作目錄是模組的目錄 */
        val tableFile = File("../../../shared/fixtures/platform/preferences-cases.json")

        /** 保存在設定檔裡的每一個鍵；語言由系統保存，收集紀錄的選擇有自己的檔案 */
        val fileKeys = listOf(
            PreferencesCodec.DEFAULT_CURRENCY_KEY,
            PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY,
            PreferencesCodec.AI_SUMMARY_ENABLED_KEY,
            PreferencesCodec.AI_SUMMARY_PROVIDER_KEY,
            PreferencesCodec.AI_SUMMARY_MODEL_KEY,
            PreferencesCodec.BIOMETRIC_UNLOCK_KEY,
        )
    }
}

/**
 * 以保存的字串找語言
 *
 * @param storedValue 保存的字串；沒有保存時為 `null`
 * @return 語言；認不得時為 `null`
 */
private fun findLanguage(storedValue: String?): PreferredLanguage? =
    PreferredLanguage.entries.firstOrNull { it.storedValue == storedValue }

/**
 * 把檔案的內容換成案例表的格式
 *
 * @receiver 檔案裡的鍵名與值
 * @param language 系統保存的語言
 * @return 加上語言之後的內容
 */
private fun Map<String, Any>.toCase(language: PreferredLanguage) = CaseStoredValues(
    strings = valuesOfType<String>() + (PreferencesCodec.LANGUAGE_KEY to language.storedValue),
    booleans = valuesOfType<Boolean>(),
    doubles = valuesOfType<Double>(),
)

/**
 * 取出一種型別的值
 *
 * @param T 值的型別
 * @receiver 鍵名與值
 * @return 這種型別的鍵名與值
 */
private inline fun <reified T> Map<String, Any>.valuesOfType(): Map<String, T> =
    mapNotNull { (key, value) -> (value as? T)?.let { key to it } }.toMap()

/** 案例表的模型是實際使用的模型，以從未收到選單時的規則和保存的選擇互相轉換 */
private val selection = AiModelSelection(allowsCustomModels = false)

/**
 * 把偏好換成案例表的格式
 *
 * @receiver 偏好
 * @return 案例表的欄位
 */
private fun Preferences.toCase() = CasePreferences(
    language = language.storedValue,
    defaultCurrencyCode = defaultCurrencyCode,
    monthlyProfitGoalTwd = monthlyProfitGoalTwd,
    isAiSummaryEnabled = isAiSummaryEnabled,
    aiSummaryProviderId = aiSummaryProviderId,
    aiSummaryModel = selection.modelInUse(aiSummaryProviderId, aiSummaryModel, menu = null),
    isBiometricUnlockEnabled = isBiometricUnlockEnabled,
    telemetryConsent = telemetryConsent.storedValue,
)

/**
 * 由 iOS 錄製的案例表
 *
 * @property formatVersion 檔案格式的版本
 * @property subject 主題名稱
 * @property cases 全部案例
 */
@Serializable
private data class CaseTable(
    val formatVersion: Int,
    val subject: String,
    val cases: List<PreferencesCase>,
)

/**
 * 一個案例
 *
 * @property name 案例名稱
 * @property input 案例的輸入
 * @property expected iOS 的結果
 */
@Serializable
private data class PreferencesCase(
    val name: String,
    val input: CaseInput,
    val expected: CaseOutput,
)

/** 案例做的事 */
@Serializable
private enum class CaseOperation {

    /** 讀出偏好 */
    @SerialName("read")
    READ,

    /** 寫入偏好後再讀回 */
    @SerialName("write")
    WRITE,
}

/**
 * 案例的輸入
 *
 * @property operation 案例做的事
 * @property stored 開始之前已經保存的內容
 * @property preferences 要寫入的偏好；讀取的案例是 `null`
 */
@Serializable
private data class CaseInput(
    val operation: CaseOperation,
    val stored: CaseStoredValues,
    val preferences: CasePreferences?,
)

/**
 * 案例的結果
 *
 * @property preferences 讀到的偏好；寫入的案例是寫入後讀回的
 * @property stored 寫入後保存的內容；讀取的案例是 `null`
 */
@Serializable
private data class CaseOutput(val preferences: CasePreferences, val stored: CaseStoredValues?) {

    /**
     * 月目標寫不成十進位字串 (不是數字或超過位數上限) 時換成共用規則的結果：使用預設值，也不保存
     *
     * @return 月目標寫得成十進位字串時是原本的內容
     */
    fun withRepresentableGoal(): CaseOutput {
        if (CanonicalDecimal.parse(preferences.monthlyProfitGoalTwd) != null) return this
        return CaseOutput(
            preferences = preferences.copy(monthlyProfitGoalTwd = Preferences.defaults.monthlyProfitGoalTwd),
            stored = stored?.copy(doubles = stored.doubles - PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY),
        )
    }
}

/** 案例表以字串表示的浮點數 */
private typealias SerializedDouble =
    @Serializable(with = DoubleTextSerializer::class)
    Double

/**
 * 保存的內容
 *
 * @property strings 各鍵保存的字串
 * @property booleans 各鍵保存的布林值
 * @property doubles 各鍵保存的浮點數，案例表以字串表示
 */
@Serializable
private data class CaseStoredValues(
    val strings: Map<String, String>,
    val booleans: Map<String, Boolean>,
    val doubles: Map<String, SerializedDouble>,
) {

    /**
     * 保存在設定檔裡的內容；語言由系統保存，收集紀錄的選擇有自己的檔案
     *
     * @return 鍵名與值
     */
    fun valuesInFile(): Map<String, Any> =
        strings - PreferencesCodec.LANGUAGE_KEY - PreferencesCodec.TELEMETRY_CONSENT_KEY + booleans + doubles
}

/**
 * 案例表裡偏好的各欄位
 *
 * @property language 語言保存的字串
 * @property defaultCurrencyCode 預設幣別代碼
 * @property monthlyProfitGoalTwd 每月淨獲利目標的十進位字串
 * @property isAiSummaryEnabled 是否啟用 AI 摘要
 * @property aiSummaryProviderId AI 摘要供應商代碼
 * @property aiSummaryModel AI 摘要實際使用的模型
 * @property isBiometricUnlockEnabled 是否啟用 App 鎖定
 * @property telemetryConsent 收集紀錄的選擇保存的字串
 */
@Serializable
private data class CasePreferences(
    val language: String,
    val defaultCurrencyCode: String,
    val monthlyProfitGoalTwd: String,
    val isAiSummaryEnabled: Boolean,
    val aiSummaryProviderId: String,
    val aiSummaryModel: String,
    val isBiometricUnlockEnabled: Boolean,
    val telemetryConsent: String,
) {

    /**
     * 換成共用模組的偏好
     *
     * @return 偏好
     */
    fun toPreferences() = Preferences(
        language = checkNotNull(findLanguage(language)) { "認不得語言 $language" },
        defaultCurrencyCode = defaultCurrencyCode,
        monthlyProfitGoalTwd = monthlyProfitGoalTwd,
        isAiSummaryEnabled = isAiSummaryEnabled,
        aiSummaryProviderId = aiSummaryProviderId,
        aiSummaryModel = selection.choice(aiSummaryProviderId, aiSummaryModel, menu = null),
        isBiometricUnlockEnabled = isBiometricUnlockEnabled,
        telemetryConsent = TelemetryConsent.entries.first { it.storedValue == telemetryConsent },
    )
}
