package com.leoho.buyledger.ui.app

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.openCustomers
import com.leoho.buyledger.testing.openExchangeRates
import com.leoho.buyledger.testing.openQuote
import com.leoho.buyledger.testing.openSettings
import com.leoho.buyledger.testing.openTab
import com.leoho.buyledger.ui.format.currencyName
import com.leoho.buyledger.ui.format.formatNumber
import com.leoho.buyledger.ui.format.formatTwd
import com.leoho.buyledger.ui.navigation.AppTab
import com.leoho.buyledger.ui.quote.itemPriceLabel
import com.leoho.buyledger.ui.quote.waitForSuggestedPrice
import kotlin.test.Test
import kotlin.test.assertEquals
import org.junit.Rule

/** 測試更多分頁與裡面的工具都點得到、朗讀得出名稱，字級兩倍時金額、設定值與按鈕也看得完整 */
class ToolAccessibilityTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "ToolAccessibilityTest")

    /** 驗證更多分頁的每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_更多_夠大而且有名稱() {
        // Given
        val screen = app.launch(SeedProfile.EMPTY)

        // When
        screen.openTab(AppTab.MORE)
        screen.waitForText(R.string.settings_more_label_exchange_rates)

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證客戶名單的每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_客戶名單_夠大而且有名稱() {
        // Given
        val screen = app.launch(SeedProfile.CUSTOMER_RANKING)

        // When
        screen.openCustomers()
        screen.waitForText("#1")

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證匯率工具的每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_匯率工具_夠大而且有名稱() {
        // Given
        val screen = app.launch(SeedProfile.EMPTY)

        // When
        screen.openExchangeRates()
        screen.waitForText(formatTwd(INITIAL_CONVERSION, screen.locale))

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證報價試算的每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_報價試算_夠大而且有名稱() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)

        // When
        screen.openQuote()
        screen.waitForDescription(screen.itemPriceLabel)

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證設定的每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_設定_夠大而且有名稱() {
        // Given
        val screen = app.launch(SeedProfile.EMPTY)

        // When
        screen.openSettings()
        screen.waitForText(R.string.settings_preference_label_enable_ai_summary)

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證字級兩倍時，匯率工具的金額、換算結果與常用金額都捲動得到而且沒有被截斷 */
    @Test
    fun layout_匯率工具字級兩倍_金額與按鈕沒有被截斷() {
        // Given
        val screen = app.launch(SeedProfile.EMPTY)
        val conversion = formatTwd(INITIAL_CONVERSION, screen.locale)
        screen.openExchangeRates()
        screen.waitForText(conversion)

        // When
        screen.setFontScale(2f)
        screen.waitForText(conversion)

        // Then
        val amountLabel = screen.string(R.string.fx_rates_action_enter_amount)
        assertEquals("150000", screen.fieldText(amountLabel))
        screen.assertFieldNotTruncated(amountLabel)
        screen.assertNotTruncated(conversion)
        screen.assertNotTruncated(formatNumber("50000", fractionDigits = 0..0))
    }

    /** 驗證字級兩倍時，報價試算的建議售價、總成本與新增費用都捲動得到而且沒有被截斷 */
    @Test
    fun layout_報價試算字級兩倍_金額與按鈕沒有被截斷() {
        // Given
        val screen = app.launch(SeedProfile.EMPTY)
        screen.openQuote()
        screen.waitForDescription(screen.itemPriceLabel)
        screen.type(screen.itemPriceLabel, "2500")
        screen.pressImeAction(screen.itemPriceLabel)
        composeRule.waitForSuggestedPrice(screen, "60")

        // When
        screen.setFontScale(2f)
        composeRule.waitForSuggestedPrice(screen, "60")

        // Then
        // 建議售價與總成本
        listOf("60", "57").forEach { screen.assertNotTruncated(formatTwd(it, screen.locale)) }
        screen.assertNotTruncated(screen.string(R.string.orders_lookup_label_add_fee))
    }

    /** 驗證字級兩倍時，設定的開關名稱、預設幣別與月目標都捲動得到而且沒有被截斷 */
    @Test
    fun layout_設定字級兩倍_設定值沒有被截斷() {
        // Given
        val screen = app.launch(
            SeedProfile.EMPTY,
            preferences = mapOf(PreferencesCodec.DEFAULT_CURRENCY_KEY to "JPY"),
        )
        screen.openSettings()

        // When
        screen.setFontScale(2f)
        screen.waitForText(R.string.settings_preference_label_enable_ai_summary)

        // Then
        val goalLabel = screen.string(R.string.dashboard_overview_label_goal_amount)
        screen.assertNotTruncated(screen.string(R.string.settings_preference_label_enable_ai_summary))
        screen.assertNotTruncated(currencyName("JPY", screen.locale))
        assertEquals("80000", screen.fieldText(goalLabel))
        screen.assertFieldNotTruncated(goalLabel)
        screen.assertNotTruncated(screen.string(R.string.app_lock_unlock_fingerprint))
    }

    /** 開啟工具時的內容 */
    private companion object {

        /** 匯率工具一開始的 150,000 韓元換算成的新台幣 */
        const val INITIAL_CONVERSION = "3420"
    }
}
