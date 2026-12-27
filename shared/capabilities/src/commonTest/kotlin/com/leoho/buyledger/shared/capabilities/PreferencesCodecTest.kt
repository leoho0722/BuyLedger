package com.leoho.buyledger.shared.capabilities

import com.leoho.buyledger.shared.parity.PreferencesCasesParity
import com.leoho.buyledger.shared.parity.preferencesCasesFixture
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試 [PreferencesCodec] 的鍵名、格式與預設值 */
class PreferencesCodecTest {

    // spectra-scenario: shared-presentation-store / Changing the default currency
    // spectra-scenario: app-localization / Invalid persisted preference falls back safely
    // spectra-scenario: ai-order-summary / A toggle saved before an identifier rename is still read
    /** 驗證讀寫偏好的鍵名、格式與結果和現行 Swift 設定服務錄下的案例表相同 */
    @Test
    fun read_偏好案例表_讀寫結果和現行設定服務相同() {
        // Given
        val fixture = preferencesCasesFixture

        // When / Then
        PreferencesCasesParity.verify(fixture)
    }

    /** 驗證沒有任何保存的值時，讀到的內容就是 [Preferences.defaults] */
    @Test
    fun read_沒有任何值_回傳預設偏好() {
        // Given
        val storage = InMemoryPreferenceStorage()

        // When
        val preferences = PreferencesCodec.read(storage)

        // Then
        assertEquals(Preferences.defaults, preferences)
    }

    /** 驗證不是有限的數字或超過十進位字串位數上限的月目標使用預設值 */
    @Test
    fun read_月目標無法寫成十進位字串_使用預設值() {
        for (stored in listOf(Double.NaN, Double.POSITIVE_INFINITY, Double.NEGATIVE_INFINITY, 1.0e40)) {
            // Given
            val storage = InMemoryPreferenceStorage(mapOf(PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY to stored))

            // When
            val preferences = PreferencesCodec.read(storage)

            // Then
            assertEquals("80000", preferences.monthlyProfitGoalTwd, "$stored")
        }
    }

    /** 驗證月目標寫成浮點數再讀回來不變 */
    @Test
    fun write_月目標來回_維持原值() {
        val goals = mapOf("0" to 0.0, "12345.67" to 12345.67, "10000000" to 10_000_000.0)
        for ((text, stored) in goals) {
            // Given
            val storage = InMemoryPreferenceStorage()

            // When
            PreferencesCodec.write(Preferences.defaults.copy(monthlyProfitGoalTwd = text), storage)

            // Then
            assertEquals<Any?>(stored, storage.values[PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY])
            assertEquals(text, PreferencesCodec.read(storage).monthlyProfitGoalTwd)
        }
    }

    /** 驗證月目標不是有限的數字時保留原本保存的值，其他欄位照常寫入 */
    @Test
    fun write_月目標不是數字_保留原值() {
        for (text in listOf("", "abc", "NaN", "Infinity")) {
            // Given
            val storage = InMemoryPreferenceStorage(mapOf(PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY to 500.0))

            // When
            PreferencesCodec.write(
                Preferences.defaults.copy(monthlyProfitGoalTwd = text, defaultCurrencyCode = "USD"),
                storage,
            )

            // Then
            assertEquals<Any?>(500.0, storage.values[PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY], text)
            assertEquals<Any?>("USD", storage.values[PreferencesCodec.DEFAULT_CURRENCY_KEY], text)
        }
    }
}
