package com.leoho.buyledger.ui.orders.list

import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.DeviceConfigurationOverride
import androidx.compose.ui.test.FontScale
import androidx.compose.ui.test.ForcedSize
import androidx.compose.ui.test.Locales
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.then
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.intl.LocaleList
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.orderlist.OrderListRow
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.isTruncated
import com.leoho.buyledger.ui.designsystem.ComponentRule
import org.junit.Rule
import java.time.ZoneOffset
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試訂單清單的標題列：多選時在窄的畫面與大字級放不放得下，以及列出的筆數 */
class OrdersScreenTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示訂單清單的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 驗證 360 dp 寬、英文而且字級兩倍時，標題的已選筆數沒有被截斷 */
    @Test
    fun selectedCount_窄畫面英文而且字級兩倍_沒有被截斷() {
        // Given
        showSelecting()

        // When
        val title = composeRule.onNodeWithText("$SELECTED_COUNT Selected", useUnmergedTree = true).assertIsDisplayed()
        val layouts = mutableListOf<TextLayoutResult>()
        title.performSemanticsAction(SemanticsActions.GetTextLayoutResult) { read -> assertTrue(read(layouts)) }

        // Then
        assertFalse(layouts.single().isTruncated, "已選筆數被截斷")
    }

    /** 驗證同樣的畫面上全選在標題列的下方，點擊後送出全選 */
    @Test
    fun selectAll_窄畫面英文而且字級兩倍_在標題列下方而且可以點擊() {
        // Given
        val intents = mutableListOf<OrderListIntent>()
        val screen = showSelecting(onIntent = { intents += it })

        // When
        screen.click(SELECT_ALL)

        // Then
        assertEquals(listOf<OrderListIntent>(OrderListIntent.SelectAllTapped), intents)
        assertTrue(screen.bounds(SELECT_ALL).top >= screen.bounds("Done").bottom, "全選和完成在同一列")
    }

    /** 驗證列出的訂單超過一千筆時，標題列顯示的數字沒有千分位，朗讀的筆數有 */
    @Test
    fun orderCount_超過一千筆_顯示的數字沒有千分位而朗讀的有() {
        // Given
        val rows = List(1_234) { index ->
            OrderListRow(
                id = "order-$index",
                customerName = "林書宇",
                status = OrderStatus.CONFIRMED,
                orderedAtEpochMillis = 0,
                itemSummary = null,
                categories = emptyList(),
                revenue = "4200",
                profit = "1018",
                canMerge = false,
            )
        }

        // When
        component.show {
            DeviceConfigurationOverride(DeviceConfigurationOverride.Locales(LocaleList("en"))) {
                OrdersScreen(previewOrderListState(rows = rows), ZoneOffset.UTC, onIntent = {}, onOrderClick = {})
            }
        }

        // Then
        composeRule.onNode(hasText("1234") and hasContentDescription("1,234 orders")).assertIsDisplayed()
    }

    /**
     * 以 360 dp 寬、英文與兩倍字級顯示多選中的訂單清單
     *
     * @param onIntent 收到畫面的意圖
     * @return 操作畫面的物件
     */
    private fun showSelecting(onIntent: (OrderListIntent) -> Unit = {}): ScreenDriver {
        val state = previewOrderListState(
            isSelecting = true,
            selectedOrderIds = (1..SELECTED_COUNT).mapTo(mutableSetOf()) { "order-$it" },
        )
        val override = DeviceConfigurationOverride.ForcedSize(DpSize(360.dp, 640.dp)) then
            DeviceConfigurationOverride.Locales(LocaleList("en")) then
            DeviceConfigurationOverride.FontScale(2f)
        return component.show {
            DeviceConfigurationOverride(override) {
                OrdersScreen(state, ZoneOffset.UTC, onIntent = onIntent, onOrderClick = {})
            }
        }
    }

    /** 測試共用的內容 */
    private companion object {

        /** 已選的筆數，兩位數 */
        const val SELECTED_COUNT = 12

        /** 全選的英文名稱 */
        const val SELECT_ALL = "Select All"
    }
}
