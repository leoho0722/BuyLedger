package com.leoho.buyledger.ui.insights

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.insights.InsightsCostItem
import com.leoho.buyledger.shared.presentation.insights.InsightsCostKind
import com.leoho.buyledger.ui.designsystem.ComponentRule
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertFalse

/** 測試成本結構在有成本與沒有成本時顯示的內容 */
class InsightsCostCardTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示卡片的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 驗證全部訂單的成本都是 0 時只有說明，沒有空的圈狀圖與中央的總成本 */
    @Test
    fun segments_沒有成本_顯示說明而不畫圖() {
        // When
        val screen = component.show { InsightsCostCard(segments = emptyList(), totalCost = "0") }

        // Then
        screen.waitForText(R.string.insights_chart_label_cost_structure)
        screen.waitForText(R.string.insights_chart_label_no_cost_data)
        assertFalse(screen.isDescribed(screen.string(R.string.common_ui_label_donut_chart_empty)), "畫了空的圈狀圖")
        assertFalse(screen.isShown(screen.string(R.string.orders_detail_label_total_cost)))
    }

    /** 驗證有成本時顯示總成本與圖例，沒有說明 */
    @Test
    fun segments_有成本_顯示總成本與圖例() {
        // Given
        val segments = listOf(InsightsCostItem(InsightsCostKind.Fee("包材費"), amount = "900"))

        // When
        val screen = component.show { InsightsCostCard(segments, totalCost = "900") }

        // Then
        screen.waitForText(R.string.orders_detail_label_total_cost)
        screen.waitForText("包材費")
        assertFalse(screen.isShown(screen.string(R.string.insights_chart_label_no_cost_data)))
    }
}
