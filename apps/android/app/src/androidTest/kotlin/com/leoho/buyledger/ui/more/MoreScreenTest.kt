package com.leoho.buyledger.ui.more

import androidx.compose.ui.test.assertHeightIsAtLeast
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.unit.dp
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.designsystem.ComponentRule
import com.leoho.buyledger.ui.navigation.AppScreenKey
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試更多分頁的入口清單 */
class MoreScreenTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示入口清單的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 依序記下開啟的畫面 */
    private val openedKeys = mutableListOf<AppScreenKey>()

    /** 驗證由上而下點選每一個入口時，各自開啟對應的畫面 */
    @Test
    fun click_每一個入口_開啟對應的畫面() {
        // Given
        val screen = component.show { MoreScreen(onOpen = { openedKeys += it }) }

        // When
        entries.keys.forEach { screen.scrollAndClick(screen.string(it)) }

        // Then
        assertEquals(entries.values.toList(), openedKeys)
    }

    /** 驗證字級放大到兩倍時，每一個入口都捲動得到，而且至少 48dp 高 */
    @Test
    fun show_字級兩倍_每一個入口都捲動得到() {
        // Given／When
        val screen = component.show(fontScale = 2f) { MoreScreen(onOpen = {}) }

        // Then
        entries.keys.forEach { labelId ->
            composeRule
                .onNode(hasText(screen.string(labelId)) and hasClickAction())
                .performScrollTo()
                .assertIsDisplayed()
                .assertHeightIsAtLeast(48.dp)
        }
    }

    /** 測試共用的入口 */
    private companion object {

        /** 入口的名稱與開啟的畫面，由上而下 */
        val entries: Map<Int, AppScreenKey> = linkedMapOf(
            R.string.settings_more_label_exchange_rates to AppScreenKey.ExchangeRates,
            R.string.settings_more_label_customers to AppScreenKey.Customers,
            R.string.orders_detail_label_order_source to AppScreenKey.OrderSources,
            R.string.orders_list_label_item_category to AppScreenKey.ProductCategories,
            R.string.orders_list_label_payment_method to AppScreenKey.PaymentMethods,
            R.string.orders_lookup_label_fee_item to AppScreenKey.FeeItems,
            R.string.orders_edit_label_reconciliation_status to AppScreenKey.ReconciliationStatuses,
            R.string.settings_more_label_quote_calculator to AppScreenKey.Quote,
            R.string.orders_edit_title_settings to AppScreenKey.Settings,
        )
    }
}
