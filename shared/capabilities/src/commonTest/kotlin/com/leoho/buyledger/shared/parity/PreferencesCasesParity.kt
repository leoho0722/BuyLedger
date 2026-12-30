package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.capabilities.AiModelSelection
import com.leoho.buyledger.shared.capabilities.InMemoryPreferenceStorage
import com.leoho.buyledger.shared.capabilities.Preferences
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlin.test.assertTrue

/**
 * 以 [PreferencesCodec] 重算偏好設定的案例表，對照檔由 Swift 的設定服務錄製
 *
 * 只有一種案例不照錄下的結果比對：月目標寫不成十進位字串 (非數字或超過位數上限) 時，共用規則使用預設值，
 * 也不寫回儲存。案例表的模型是實際使用的模型，以從未收到選單時的 [AiModelSelection] 和保存的選擇互相轉換
 */
internal object PreferencesCasesParity {

    /** 決定實際使用的模型；沒有選單時和是否使用選單以外的模型無關 */
    private val selection = AiModelSelection(allowsCustomModels = false)

    /**
     * 重算 [fixture] 的每個案例並比對
     *
     * @param fixture 偏好設定的案例表
     * @throws AssertionError 任何案例失敗，或案例表沒有案例時
     */
    fun verify(fixture: ParityFixture) {
        assertTrue(fixture.cases.isNotEmpty(), "${fixture.subject} 沒有案例")
        val failures = fixture.cases.mapNotNull { case ->
            difference(case)?.let { "${fixture.subject}／${case.name}：$it" }
        }
        println("${fixture.subject}：執行 ${fixture.cases.size} 個案例")
        assertTrue(failures.isEmpty(), failures.joinToString("\n"))
    }

    /**
     * 比對一個案例
     *
     * @param case 要比對的案例
     * @return 第一個不同的欄位，或讀寫時發生的例外；相同時為 `null`
     */
    private fun difference(case: ParityCase): String? = try {
        val input = Json.decodeFromJsonElement(Input.serializer(), case.input)
        val recorded = Json.decodeFromJsonElement(Output.serializer(), case.expected)
        firstDifference(
            Json.encodeToJsonElement(Output.serializer(), recorded.withRepresentableGoal()),
            Json.encodeToJsonElement(Output.serializer(), compute(input)),
        )
    } catch (error: Exception) {
        "計算時發生例外，$error"
    }

    /**
     * 以記憶體內的儲存讀寫一個案例
     *
     * @param input 案例的輸入
     * @return 讀到的偏好與寫入後的儲存內容
     * @throws IllegalArgumentException 寫入案例沒有偏好，或浮點數字串無法讀取時
     */
    private fun compute(input: Input): Output {
        val initialValues: Map<String, Any> = buildMap {
            putAll(input.stored.strings)
            putAll(input.stored.booleans)
            putAll(input.stored.doubles.mapValues { it.value.toDouble() })
        }
        val storage = InMemoryPreferenceStorage(initialValues)

        return when (input.operation) {
            Operation.READ -> Output(PreferencesCodec(storage).read().toSnapshot(), stored = null)

            Operation.WRITE -> {
                val preferences = requireNotNull(input.preferences) { "write 需要 preferences" }
                PreferencesCodec(storage).write(preferences.toPreferences())
                Output(PreferencesCodec(storage).read().toSnapshot(), storage.storedValues())
            }
        }
    }

    /**
     * 把寫不成十進位字串的月目標換成共用規則的結果
     *
     * @return 月目標寫得成十進位字串時是原本的內容；否則月目標是預設值，儲存內容沒有月目標
     */
    private fun Output.withRepresentableGoal(): Output {
        if (CanonicalDecimal.parse(preferences.monthlyProfitGoalTwd) != null) return this

        return Output(
            preferences = preferences.copy(monthlyProfitGoalTwd = Preferences.defaults.monthlyProfitGoalTwd),
            stored = stored?.copy(doubles = stored.doubles - PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY),
        )
    }

    /**
     * 由案例表的欄位組出偏好
     *
     * @return 偏好
     * @throws NoSuchElementException 認不得介面語言或收集紀錄的選擇時
     */
    private fun Snapshot.toPreferences(): Preferences = Preferences(
        language = PreferredLanguage.entries.first { it.storedValue == language },
        defaultCurrencyCode = defaultCurrencyCode,
        monthlyProfitGoalTwd = monthlyProfitGoalTwd,
        isAiSummaryEnabled = isAiSummaryEnabled,
        aiSummaryProviderId = aiSummaryProviderId,
        aiSummaryModel = selection.choice(aiSummaryProviderId, aiSummaryModel, menu = null),
        isBiometricUnlockEnabled = isBiometricUnlockEnabled,
        telemetryConsent = TelemetryConsent.entries.first { it.storedValue == telemetryConsent },
    )

    /**
     * 把偏好寫成案例表的欄位
     *
     * @return 案例表的欄位
     */
    private fun Preferences.toSnapshot(): Snapshot = Snapshot(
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
     * 整理儲存目前的內容
     *
     * @return 依值的型別分開的內容
     */
    private fun InMemoryPreferenceStorage.storedValues(): StoredValues = StoredValues(
        strings = valuesOfType<String>(),
        booleans = valuesOfType<Boolean>(),
        doubles = valuesOfType<Double>().mapValues { it.value.decimalText() },
    )

    /**
     * 取出指定型別的內容
     *
     * @param T 值的型別
     * @return 鍵名與值
     */
    private inline fun <reified T> InMemoryPreferenceStorage.valuesOfType(): Map<String, T> =
        values.mapNotNull { (key, value) -> (value as? T)?.let { key to it } }.toMap()

    /**
     * 把浮點數寫成案例表的字串
     *
     * @return 能讀回同一個浮點數的最短十進位字串；不是有限的數字時是 `NaN` 或 `Infinity`
     */
    private fun Double.decimalText(): String =
        if (isFinite()) CanonicalDecimal.format(BigDecimal.parseString(toString())) else toString()

    /** 案例做的事 */
    @Serializable
    private enum class Operation {

        /** 讀出偏好 */
        @SerialName("read")
        READ,

        /** 寫入偏好後再讀回 */
        @SerialName("write")
        WRITE,
    }

    /**
     * 偏好儲存的原始內容
     *
     * @property strings 各鍵保存的字串
     * @property booleans 各鍵保存的布林值
     * @property doubles 各鍵保存的浮點數，以字串表示
     */
    @Serializable
    private data class StoredValues(
        val strings: Map<String, String>,
        val booleans: Map<String, Boolean>,
        val doubles: Map<String, String>,
    )

    /**
     * 案例表裡偏好的各欄位
     *
     * @property language 介面語言保存的字串
     * @property defaultCurrencyCode 預設幣別代碼
     * @property monthlyProfitGoalTwd 每月淨獲利目標的十進位字串
     * @property isAiSummaryEnabled 是否啟用 AI 摘要
     * @property aiSummaryProviderId AI 摘要供應商代碼
     * @property aiSummaryModel AI 摘要實際使用的模型
     * @property isBiometricUnlockEnabled 是否啟用 App 鎖定
     * @property telemetryConsent 收集紀錄的選擇保存的字串
     */
    @Serializable
    private data class Snapshot(
        val language: String,
        val defaultCurrencyCode: String,
        val monthlyProfitGoalTwd: String,
        val isAiSummaryEnabled: Boolean,
        val aiSummaryProviderId: String,
        val aiSummaryModel: String,
        val isBiometricUnlockEnabled: Boolean,
        val telemetryConsent: String,
    )

    /**
     * 案例的輸入
     *
     * @property operation 案例做的事
     * @property stored 動作之前儲存已有的內容
     * @property preferences 要寫入的偏好，讀取案例是 `null`
     */
    @Serializable
    private class Input(
        val operation: Operation,
        val stored: StoredValues,
        val preferences: Snapshot?,
    )

    /**
     * 案例的結果
     *
     * @property preferences 讀到的偏好；寫入案例是寫入後讀回的內容
     * @property stored 寫入後儲存的內容，讀取案例是 `null`
     */
    @Serializable
    private data class Output(val preferences: Snapshot, val stored: StoredValues?)
}
