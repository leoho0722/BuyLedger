package com.leoho.buyledger.ui.insights

import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.insights.InsightsCategoryItem
import com.leoho.buyledger.shared.presentation.insights.InsightsContent
import com.leoho.buyledger.shared.presentation.insights.InsightsRange
import com.leoho.buyledger.shared.presentation.insights.InsightsState
import com.leoho.buyledger.ui.dashboard.spokenDescriptions
import com.leoho.buyledger.ui.designsystem.ComponentRule
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試分析各種內容交給 TalkBack 的元素：空狀態的插圖、排行的箭頭與讀取中的佔位 */
class InsightsScreenTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示分析的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 驗證沒有訂單時只朗讀標題與說明，空狀態的插圖沒有說明 */
    @Test
    fun empty_沒有訂單_插圖不朗讀() {
        // Given
        val state = InsightsState(InsightsRange.TWELVE_MONTHS, InsightsContent.Empty)

        // When
        val screen = component.show { InsightsScreen(state, onIntent = {}) }
        screen.waitForText(R.string.insights_chart_label_not_enough_data_for_insights)

        // Then
        assertEquals(emptyList(), composeRule.spokenDescriptions())
        assertEquals(
            listOf(
                screen.string(R.string.orders_filter_title_insights),
                screen.string(R.string.insights_chart_label_not_enough_data_for_insights),
                screen.string(R.string.insights_chart_message_add_few_orders),
            ),
            screen.texts,
        )
    }

    // spectra-scenario: assistive-announcement-hygiene / Row disclosure indicator is not announced
    /** 驗證類別排行的一列只朗讀名次與名稱，金額後面的箭頭沒有說明 */
    @Test
    fun categoryRow_有箭頭_不朗讀箭頭() {
        // Given
        val categories = listOf(InsightsCategoryItem("美妝保養", profit = "8600", ratio = 1.0))

        // When
        component.show { InsightsCategoryCard(categories, onSelect = {}) }

        // Then
        assertEquals(emptyList(), composeRule.spokenDescriptions())
        val row = composeRule.onNode(hasClickAction()).fetchSemanticsNode()
        assertEquals(listOf("1. 美妝保養"), row.config[SemanticsProperties.Text].map { it.text })
    }

    /** 驗證讀取中只朗讀「載入中」，除了標題沒有任何文字或數值 */
    @Test
    fun loading_讀取中_不顯示任何數值() {
        // Given
        val state = InsightsState(InsightsRange.TWELVE_MONTHS, InsightsContent.Loading)

        // When
        val screen = component.show { InsightsScreen(state, onIntent = {}) }
        val loading = screen.string(R.string.common_action_label_loading)
        screen.waitForDescription(loading)

        // Then
        assertEquals(listOf(screen.string(R.string.orders_filter_title_insights)), screen.texts)
        assertEquals(listOf(loading), composeRule.spokenDescriptions())
        composeRule
            .onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.StateDescription))
            .assertCountEquals(0)
    }
}
