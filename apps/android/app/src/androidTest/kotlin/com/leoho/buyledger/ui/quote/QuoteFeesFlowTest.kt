package com.leoho.buyledger.ui.quote

import androidx.annotation.StringRes
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasStateDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.openQuote
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試報價試算的訂單來源、付款方式與費用；帳本只有主檔，匯率由替身提供 */
class QuoteFeesFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "QuoteFeesFlowTest")

    // spectra-scenario: quote-pricing-formula / The payment method waits for the order source
    /** 驗證還沒選擇訂單來源時不能選擇付款方式，並說明要先選來源 */
    @Test
    fun launch_還沒選擇訂單來源_不能選擇付款方式() {
        // When
        val screen = launch()

        // Then
        composeRule.onNode(hasText(screen.string(R.string.orders_list_label_payment_method))).assertIsNotEnabled()
        assertTrue(screen.isShown(screen.string(R.string.quote_calculator_label_select_order_source_first)))
    }

    // spectra-scenario: quote-pricing-formula / Selecting a source and payment method brings in their fees
    /** 驗證選擇蝦皮與信用卡後，兩列顯示選擇的項目並帶入各自的費用，建議售價也計入 */
    @Test
    fun selectSource_選蝦皮與信用卡_帶入費用並算出建議售價() {
        // Given
        val screen = launch()

        // When
        selectSourceAndPaymentMethod(screen)
        screen.type(screen.itemPriceLabel, "9700")

        // Then
        // 換算後加上刷卡手續費 1.5%，再除以 1 - 5% - 2%，進位到 10 元
        composeRule.waitForSuggestedPrice(screen, "250")
        assertSelection(screen, R.string.orders_detail_label_order_source, SeedFixtures.Lookups.SHOPEE)
        assertSelection(screen, R.string.orders_list_label_payment_method, SeedFixtures.Lookups.CREDIT_CARD)
        assertEquals("5.00", screen.fieldText(SeedFixtures.Lookups.PLATFORM_FEE))
        assertEquals("2.00", screen.fieldText(SeedFixtures.Lookups.PAYMENT_FEE))
    }

    // spectra-scenario: quote-pricing-formula / Reaching the bound produces an explanation, not a number
    // spectra-scenario: quote-pricing-formula / Lowering the target restores the figures
    /** 驗證目標毛利加上抽成達到 100% 時不顯示售價並說明原因，降低之後恢復 */
    @Test
    fun type_目標毛利到上限再降回_先顯示說明再恢復售價() {
        // Given
        val screen = launch()
        val marginLabel = screen.string(R.string.quote_calculator_label_target_margin)
        val limitMessage = screen.string(R.string.quote_calculator_message_available_share_limit_notice, "100%")
        selectSourceAndPaymentMethod(screen)
        screen.type(screen.itemPriceLabel, "9700")
        composeRule.waitForSuggestedPrice(screen, "250")

        // When
        screen.replaceText(marginLabel, "93")
        composeRule.waitForSuggestedPrice(screen, price = null)
        val explainsLimit = screen.isShown(limitMessage)
        screen.replaceText(marginLabel, "50")

        // Then
        composeRule.waitForSuggestedPrice(screen, "530")
        assertTrue(explainsLimit, "沒有說明為什麼算不出售價")
        assertFalse(screen.isShown(limitMessage))
    }

    /** 驗證刪除正在輸入的費用時，那一列消失，鍵盤收起，其他費用還在 */
    @Test
    fun deleteFee_正在輸入該費用_移除該列而且保留其他費用() {
        // Given
        val screen = launch()
        selectSourceAndPaymentMethod(screen)
        screen.type(SeedFixtures.Lookups.PLATFORM_FEE, "8")

        // When
        val deleteButton = hasStateDescription(SeedFixtures.Lookups.PLATFORM_FEE) and
            hasContentDescription(screen.string(R.string.common_action_button_delete))
        composeRule.onNode(deleteButton).performScrollTo().performClick()

        // Then
        composeRule.waitUntil("鍵盤收起", QUOTE_TIMEOUT_MILLIS) { !screen.isKeyboardShown() }
        assertFalse(screen.isDescribed(SeedFixtures.Lookups.PLATFORM_FEE), "刪除的費用還在")
        assertEquals("2.00", screen.fieldText(SeedFixtures.Lookups.PAYMENT_FEE))
    }

    /**
     * 開啟 App 的報價試算
     *
     * @return 顯示著報價試算的畫面，測試結束時關閉
     */
    private fun launch(): ScreenDriver {
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openQuote()
        return screen
    }

    /**
     * 依序選擇蝦皮與信用卡
     *
     * @param screen 顯示著報價試算的畫面
     */
    private fun selectSourceAndPaymentMethod(screen: ScreenDriver) {
        val sourcePicker = screen.openQuotePicker(
            rowId = R.string.orders_detail_label_order_source,
            titleId = R.string.orders_edit_label_select_order_source,
        )
        screen.revealAndClick(SeedFixtures.Lookups.SHOPEE)
        screen.waitUntilGone(sourcePicker)
        val paymentPicker = screen.openQuotePicker(
            rowId = R.string.orders_list_label_payment_method,
            titleId = R.string.orders_list_label_select_payment_method,
        )
        screen.revealAndClick(SeedFixtures.Lookups.CREDIT_CARD)
        screen.waitUntilGone(paymentPicker)
    }

    /**
     * 確認一列顯示的是選擇的項目
     *
     * @param screen 顯示著報價試算的畫面
     * @param labelId 這一列名稱的字串資源
     * @param name 選擇的項目
     */
    private fun assertSelection(
        screen: ScreenDriver,
        @StringRes labelId: Int,
        name: String,
    ) {
        val label = screen.string(labelId)
        composeRule.onNode(hasText(label) and hasText(name)).assertExists("$label 沒有顯示 $name")
    }
}
