package com.leoho.buyledger.ui.format

import androidx.compose.ui.test.DeviceConfigurationOverride
import androidx.compose.ui.test.Locales
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.text.intl.LocaleList
import com.leoho.buyledger.shared.presentation.quote.QuoteEstimate
import com.leoho.buyledger.ui.designsystem.ComponentRule
import com.leoho.buyledger.ui.quote.QuotePriceCard
import kotlin.test.Test
import kotlin.test.assertTrue
import org.junit.Rule

/** 測試格式採用的語言和字串資源相同 */
class CurrentLocaleTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示元件的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 驗證裝置的第一個語言是 App 不支援的日文、第二個是英文時，字串與金額都是英文，不會各用一種語言 */
    @Test
    fun currentLocale_語言清單是日文與英文_字串與金額都是英文() {
        // Given
        val languages = DeviceConfigurationOverride.Locales(LocaleList("ja-JP,en-US"))
        val estimate =
            QuoteEstimate.Available("1630", profit = null, costLines = emptyList(), totalCostTwd = "1000")

        // When
        val screen = component.show {
            DeviceConfigurationOverride(languages) { QuotePriceCard(estimate) }
        }

        // Then
        screen.waitForText("SUGGESTED PRICE")
        assertTrue(screen.isShown("NT$1,630"), "金額不是英文的格式")
    }
}
