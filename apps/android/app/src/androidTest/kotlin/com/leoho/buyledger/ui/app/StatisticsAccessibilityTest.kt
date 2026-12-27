package com.leoho.buyledger.ui.app

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.openTab
import com.leoho.buyledger.ui.format.formatTwd
import com.leoho.buyledger.ui.navigation.AppTab
import kotlin.test.Test
import org.junit.Rule

/** 測試總覽與分析都點得到、朗讀得出名稱，字級兩倍時分析的期間與金額也看得完整 */
class StatisticsAccessibilityTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "StatisticsAccessibilityTest")

    /** 驗證總覽的每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_總覽_夠大而且有名稱() {
        // When
        val screen = app.launch(SeedProfile.CAMPAIGNS_WITH_ORDERS)
        screen.waitForText(SeedFixtures.Campaigns.KOREA_NAME)

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證分析的每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_分析_夠大而且有名稱() {
        // Given
        val screen = app.launch(SeedProfile.CAMPAIGNS_WITH_ORDERS)

        // When
        screen.openTab(AppTab.INSIGHTS)
        screen.waitForText(R.string.insights_chart_label_category_ranking)

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證字級兩倍時，分析的期間、淨利與成本都捲動得到而且沒有被截斷 */
    @Test
    fun layout_分析字級兩倍_期間與金額沒有被截斷() {
        // Given
        val screen = app.launch(SeedProfile.REVENUE_ATTRIBUTION)
        screen.openTab(AppTab.INSIGHTS)
        screen.waitForText(R.string.insights_chart_label_category_ranking)

        // When
        screen.setFontScale(2f)
        screen.waitForText(R.string.insights_chart_label_category_ranking)

        // Then
        listOf(
            R.string.insights_chart_label_thirty_days,
            R.string.insights_chart_label_six_months,
            R.string.dashboard_overview_label_twelve_months,
        ).forEach { screen.assertNotTruncated(screen.string(it)) }
        // 期間的淨利與商品成本
        listOf("6155", "11000").forEach { screen.assertNotTruncated(formatTwd(it, screen.locale)) }
    }
}
