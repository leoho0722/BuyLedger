package com.leoho.buyledger.shared.capabilities

import com.ionspin.kotlin.bignum.integer.BigInteger
import com.ionspin.kotlin.bignum.integer.toBigInteger
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import kotlin.math.abs

/**
 * 偏好設定在鍵值儲存中的鍵名、格式與預設值
 *
 * @property storage 平台的鍵值儲存
 */
public class PreferencesCodec(private val storage: PreferenceStorage) {

    /**
     * 讀出目前的偏好
     *
     * 沒有值或認不得的內容使用 [Preferences.defaults]；沒有供應商或認不得時，已保存的模型也不採用，改為跟隨預設
     *
     * @return 目前的偏好
     */
    public fun read(): Preferences {
        val storedProvider = storage.string(AI_SUMMARY_PROVIDER_KEY)?.let { AiSummaryProviderOption.find(it) }
        val storedModel = storedProvider?.let { storage.string(AI_SUMMARY_MODEL_KEY) }
        val storedLanguage = storage.string(LANGUAGE_KEY)
        val storedConsent = storage.string(TELEMETRY_CONSENT_KEY)

        return Preferences(
            language = PreferredLanguage.entries.firstOrNull { it.storedValue == storedLanguage }
                ?: Preferences.defaults.language,
            defaultCurrencyCode = storage
                .string(DEFAULT_CURRENCY_KEY)
                .orEmpty()
                .ifEmpty { Preferences.defaults.defaultCurrencyCode },
            monthlyProfitGoalTwd = readMonthlyProfitGoal(),
            isAiSummaryEnabled = storage.boolean(AI_SUMMARY_ENABLED_KEY),
            aiSummaryProviderId = (storedProvider ?: AiSummaryProviderOption.defaultOption).id,
            aiSummaryModel = storedModel?.ifEmpty { null },
            isBiometricUnlockEnabled = storage.boolean(BIOMETRIC_UNLOCK_KEY),
            telemetryConsent = TelemetryConsent.entries.firstOrNull { it.storedValue == storedConsent }
                ?: Preferences.defaults.telemetryConsent,
        )
    }

    /**
     * 保存整份偏好
     *
     * 月目標不是正規化十進位字串時不寫入，保留原本的值
     *
     * @param preferences 要保存的偏好
     */
    public fun write(preferences: Preferences) {
        storage.setString(LANGUAGE_KEY, preferences.language.storedValue)
        storage.setString(DEFAULT_CURRENCY_KEY, preferences.defaultCurrencyCode)
        if (CanonicalDecimal.parse(preferences.monthlyProfitGoalTwd) != null) {
            val goal = swiftDoubleValue(preferences.monthlyProfitGoalTwd)
            storage.setDouble(MONTHLY_PROFIT_GOAL_KEY, goal)
        }
        storage.setBoolean(AI_SUMMARY_ENABLED_KEY, preferences.isAiSummaryEnabled)
        storage.setString(AI_SUMMARY_PROVIDER_KEY, preferences.aiSummaryProviderId)
        storage.setString(AI_SUMMARY_MODEL_KEY, preferences.aiSummaryModel.orEmpty())
        storage.setBoolean(BIOMETRIC_UNLOCK_KEY, preferences.isBiometricUnlockEnabled)
        storage.setString(TELEMETRY_CONSENT_KEY, preferences.telemetryConsent.storedValue)
    }

    /**
     * 讀出月目標並轉成十進位字串
     *
     * 以 Swift 的算法轉換，結果和 iOS 讀出同一個保存值時相同，見 [swiftDecimalText]
     *
     * @return 正規化十進位字串；沒有值、不是有限的數字或超過十進位字串的位數上限時是預設值
     */
    private fun readMonthlyProfitGoal(): String {
        val fallback = Preferences.defaults.monthlyProfitGoalTwd
        if (!storage.hasValue(MONTHLY_PROFIT_GOAL_KEY)) return fallback

        val value = storage.double(MONTHLY_PROFIT_GOAL_KEY)
        if (!value.isFinite()) return fallback

        val text = swiftDecimalText(value)
        return if (CanonicalDecimal.parse(text) == null) fallback else text
    }

    /**
     * 和 Swift `Decimal(_: Double)` 相同的十進位字串
     *
     * iOS 以浮點數保存月目標，兩個方向都不是最接近的值；算法不同時，同一個保存值在兩個平台會讀出不同的金額
     *
     * 把絕對值乘或除以十，直到是小於 [MANTISSA_LIMIT] 的最大值，再取整數部分當尾數
     *
     * @param value 有限的浮點數
     * @return 沒有多餘的零的十進位字串
     */
    private fun swiftDecimalText(value: Double): String {
        if (value == 0.0) return "0"

        var magnitude = abs(value)
        var exponent = 0
        while (magnitude < MANTISSA_LIMIT) {
            magnitude *= DECIMAL_BASE
            exponent--
        }
        while (magnitude >= MANTISSA_LIMIT) {
            magnitude /= DECIMAL_BASE
            exponent++
        }

        val digits = magnitude.toULong().toString()
        val unsigned = if (exponent >= 0) {
            digits + "0".repeat(exponent)
        } else {
            val padded = digits.padStart(1 - exponent, '0')
            "${padded.dropLast(-exponent)}.${padded.takeLast(-exponent)}".trimEnd('0').trimEnd('.')
        }
        return if (value < 0) "-$unsigned" else unsigned
    }

    /**
     * 和 Swift `NSDecimalNumber.doubleValue` 相同的浮點數
     *
     * 尾數由高到低逐段累加成浮點數，再一次一次除以十
     *
     * @param text 正規化十進位字串
     * @return 對應的浮點數
     */
    private fun swiftDoubleValue(text: String): Double {
        val unsigned = text.removePrefix("-")
        val fractionLength = unsigned.substringAfter('.', missingDelimiterValue = "").length
        val mantissa = BigInteger.parseString(unsigned.replace(".", ""))

        var magnitude = mantissaChunks(mantissa).fold(0.0) { sum, chunk -> sum * CHUNK_SIZE + chunk }
        repeat(fractionLength) { magnitude /= DECIMAL_BASE }
        return if (text.startsWith("-")) -magnitude else magnitude
    }

    /**
     * 尾數的各段，由高到低
     *
     * @param mantissa 不是負數的尾數
     * @return 每一段的值；零沒有任何一段
     */
    private fun mantissaChunks(mantissa: BigInteger): List<Double> {
        val size = (1 shl CHUNK_BITS).toBigInteger()
        val lowToHigh = mutableListOf<Double>()
        var rest = mantissa
        while (!rest.isZero()) {
            val (quotient, remainder) = rest.divideAndRemainder(size)
            lowToHigh += remainder.intValue().toDouble()
            rest = quotient
        }
        return lowToHigh.reversed()
    }

    /** 各偏好的鍵名，以及浮點數轉換用的常數 */
    public companion object {

        /** 介面語言的鍵 */
        public const val LANGUAGE_KEY: String = "settings.language"

        /** 預設幣別的鍵 */
        public const val DEFAULT_CURRENCY_KEY: String = "settings.defaultCurrency"

        /** 每月淨獲利目標的鍵，以浮點數保存 */
        public const val MONTHLY_PROFIT_GOAL_KEY: String = "settings.monthlyProfitGoalTwd"

        /** AI 摘要開關的鍵 */
        public const val AI_SUMMARY_ENABLED_KEY: String = "settings.useAiSummary"

        /** AI 摘要供應商的鍵 */
        public const val AI_SUMMARY_PROVIDER_KEY: String = "settings.aiSummaryProvider"

        /** AI 摘要模型的鍵；空字串代表跟隨供應商的預設模型 */
        public const val AI_SUMMARY_MODEL_KEY: String = "settings.aiSummaryModel"

        /** App 鎖定開關的鍵 */
        public const val BIOMETRIC_UNLOCK_KEY: String = "settings.isBiometricUnlockEnabled"

        /** 是否同意收集紀錄的鍵 */
        public const val TELEMETRY_CONSENT_KEY: String = "settings.telemetryConsent"

        /** 浮點數轉換時尾數的上限，2 的 64 次方 */
        private const val MANTISSA_LIMIT: Double = 18446744073709551616.0

        /** 十進位的基數 */
        private const val DECIMAL_BASE: Double = 10.0

        /** Swift 把尾數分段保存，每一段的位元數 */
        private const val CHUNK_BITS: Int = 16

        /** 每一段的大小，2 的 16 次方 */
        private const val CHUNK_SIZE: Double = 65536.0
    }
}
