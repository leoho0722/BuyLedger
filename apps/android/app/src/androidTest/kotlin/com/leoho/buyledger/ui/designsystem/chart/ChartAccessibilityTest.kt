package com.leoho.buyledger.ui.designsystem.chart

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.DeviceConfigurationOverride
import androidx.compose.ui.test.FontScale
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotDisplayed
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasStateDescription
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.unit.dp
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestContentHost
import com.leoho.buyledger.testing.contentWithoutScreenReaderStop
import com.leoho.buyledger.testing.screenReaderStops
import com.leoho.buyledger.ui.designsystem.LedgerPalette
import io.github.leoho0722.leokit.LKTheme
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 測試四種圖表交給 TalkBack 的內容、放不下時一開始顯示的位置，以及大字級時的版面 */
class ChartAccessibilityTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 只有一張圖表的畫面 */
    private var openedHost: TestContentHost? = null

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面 */
    @AfterTest
    fun tearDown() {
        openedScreen?.close()
        openedHost?.close()
    }

    // spectra-scenario: chart-accessibility / Bar chart announces each bar
    /** 驗證長條圖的每一條都能讀出名稱與數值，摘要指出最高與最低的一筆，負值也算在內 */
    @Test
    fun barChart_有正值與負值_逐條朗讀而且摘要指出最高與最低() {
        // Given
        val bars = listOf(
            BarChartValue("1 月", value = 82.0, valueDescription = "NT$82"),
            BarChartValue("2 月", value = -36.0, valueDescription = "-NT$36"),
            BarChartValue("3 月", value = 142.0, valueDescription = "NT$142"),
        )

        // When
        val screen = show { BLBarChart(bars) }

        // Then
        bars.forEach { findDatum(it.label, it.valueDescription).assertIsDisplayed() }
        val summary = screen.activity.resources.getQuantityString(
            R.plurals.common_ui_accessibility_bar_chart_summary,
            3,
            3,
            "3 月",
            "NT$142",
            "2 月",
            "-NT$36",
        )
        composeRule.onNode(hasContentDescription(summary)).assertIsDisplayed()
    }

    // spectra-scenario: chart-accessibility / A chart on a platform without a native chart description
    /** 驗證三天的長條圖先讀到摘要，再依圖上由左到右的順序讀到每一天的名稱與數值 */
    @Test
    fun barChart_三天的資料_先讀摘要再依序讀每一天() {
        // Given
        val bars = makeDailyBars(4).take(3)

        // When
        val screen = show { BLBarChart(bars) }

        // Then
        val nodes = composeRule
            .onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.ContentDescription))
            .fetchSemanticsNodes()
        val summary = screen.activity.resources.getQuantityString(
            R.plurals.common_ui_accessibility_bar_chart_summary,
            3,
            3,
            "4/3",
            "NT$3",
            "4/1",
            "NT$1",
        )
        assertEquals(
            listOf<Pair<String, String?>>(summary to null) + bars.map { it.label to it.valueDescription },
            nodes.map { node ->
                node.config[SemanticsProperties.ContentDescription].single() to
                    node.config.getOrNull(SemanticsProperties.StateDescription)
            },
        )
        val barPositions = nodes.drop(1).map { it.positionInRoot.x }
        assertEquals(barPositions.distinct().sorted(), barPositions, "每一天沒有依圖上的順序由左到右")
    }

    // spectra-scenario: chart-accessibility / A chart on a platform without a native chart description
    /** 驗證四種圖表的摘要都是 TalkBack 自己的停留點，不會由外層的容器代為朗讀 */
    @Test
    fun charts_四種圖表_摘要是自己的停留點() {
        // Given／When
        val screen = show {
            Column {
                BLBarChart(makeDailyBars(3).takeLast(3))
                BLDonutChart(
                    centerTitle = "總支出",
                    centerValue = "NT$600",
                    segments = listOf(makeSegment("cost", "商品成本", amount = 420.0)),
                )
                BLHeatmap(heatmapValues, maxCount = 5, weekdayLabels)
                BLSparkline(makeSparklineValues(12.0, 18.0), summary = "近七天獲利上升")
            }
        }
        screen.waitForDescription("近七天獲利上升")

        // Then
        val resources = screen.activity.resources
        val summaries = listOf(
            resources.getQuantityString(
                R.plurals.common_ui_accessibility_bar_chart_summary,
                3,
                3,
                "3/30",
                "NT$30",
                "3/28",
                "NT$28",
            ),
            resources.getQuantityString(
                R.plurals.common_ui_accessibility_donut_chart_summary,
                1,
                1,
                "商品成本",
                describe(420.0),
            ),
            resources.getQuantityString(
                R.plurals.insights_chart_accessibility_heatmap_summary,
                5,
                ChartDefaults.HEATMAP_WEEK_COUNT,
                "5",
            ),
            "近七天獲利上升",
        )
        assertEquals(summaries, screenReaderStops().filter { it in summaries })
        assertEquals(emptyList(), contentWithoutScreenReaderStop())
    }

    // spectra-scenario: chart-accessibility / Empty chart announces absence of data
    /** 驗證長條圖、圈狀圖與熱度圖沒有資料時，朗讀的是沒有資料的說明 */
    @Test
    fun emptyChart_沒有資料_朗讀沒有資料() {
        // Given／When
        val screen = show {
            Column {
                BLBarChart(emptyList())
                BLDonutChart(centerTitle = "總支出", centerValue = "—", segments = emptyList())
                BLHeatmap(values = emptyList(), maxCount = 1, weekdayLabels = List(7) { "" })
            }
        }

        // Then
        listOf(
            screen.string(R.string.common_ui_label_bar_chart_empty),
            screen.string(R.string.common_ui_label_donut_chart_empty),
            screen.string(R.string.insights_chart_accessibility_heatmap_empty, ChartDefaults.HEATMAP_WEEK_COUNT),
        ).forEach { composeRule.onNode(hasContentDescription(it)).assertExists() }
    }

    // spectra-scenario: chart-accessibility / Donut chart announces each segment
    // spectra-scenario: chart-accessibility / Segment names reach the accessibility tree
    /** 驗證圈狀圖的每一段都能讀出名稱與數值，占比是 0 的也讀得到，中央的標題與數值合併朗讀 */
    @Test
    fun donutChart_有多個區段_逐段朗讀而且摘要指出占比最高的一段() {
        // Given
        val amounts = listOf("商品成本" to 420.0, "國際運費" to 180.0, "包材費" to 0.0)

        // When
        val screen = show {
            BLDonutChart(
                centerTitle = "總支出",
                centerValue = "NT$600",
                segments = amounts.map { (name, amount) -> makeSegment(name, name, amount) },
            )
        }

        // Then
        amounts.forEach { (name, amount) -> findDatum(name, describe(amount)).assertIsDisplayed() }
        val summary = screen.activity.resources.getQuantityString(
            R.plurals.common_ui_accessibility_donut_chart_summary,
            3,
            3,
            "商品成本",
            "NT$420",
        )
        composeRule.onNode(hasContentDescription(summary)).assertIsDisplayed()
        val center = composeRule.onNode(
            SemanticsMatcher("中央的標題與數值") { node ->
                node.config.getOrElse(SemanticsProperties.Text) { emptyList() }.map { it.text } ==
                    listOf("總支出", "NT$600")
            },
        )
        center.assertIsDisplayed()
    }

    // spectra-scenario: order-fee-items / A fee item named like a fixed segment stays separate
    /** 驗證費用項目和固定的成本同名時，仍是兩個各自朗讀的區段 */
    @Test
    fun donutChart_兩段名稱相同_仍是兩個朗讀的區段() {
        // Given／When
        show {
            BLDonutChart(
                centerTitle = "總支出",
                centerValue = "NT$300",
                segments = listOf(
                    makeSegment("shipping", "國際運費", amount = 200.0),
                    makeSegment("fee-0", "國際運費", amount = 100.0),
                ),
            )
        }

        // Then
        composeRule.onAllNodes(hasContentDescription("國際運費")).assertCountEquals(2)
        findDatum("國際運費", describe(200.0)).assertIsDisplayed()
        findDatum("國際運費", describe(100.0)).assertIsDisplayed()
    }

    // spectra-scenario: chart-accessibility / Sparkline is either described or hidden
    /** 驗證走勢圖有說明時讀得到，沒有說明時連同每個資料點都不在無障礙樹裡 */
    @Test
    fun sparkline_有沒有說明_讀得到或完全隱藏() {
        // Given
        val data = makeSparklineValues(12.0, 18.0, 15.0)
        var summary by mutableStateOf<String?>("近七天獲利上升")
        show { BLSparkline(data, summary, Modifier.testTag(CHART_TAG)) }
        composeRule.onNodeWithTag(CHART_TAG).assertExists()
        composeRule.onNode(hasContentDescription("近七天獲利上升")).assertIsDisplayed()

        // When
        composeRule.runOnUiThread { summary = null }

        // Then
        composeRule.onNodeWithTag(CHART_TAG).assertExists()
        composeRule
            .onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.ContentDescription))
            .assertCountEquals(0)
        composeRule.onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.StateDescription)).assertCountEquals(0)
    }

    // spectra-scenario: chart-accessibility / A chart on a platform without a native chart description
    /** 驗證走勢圖先讀到趨勢，再依圖上由左到右的順序讀到每一點的名稱與數值，負值也讀得到 */
    @Test
    fun sparkline_三個資料點_先讀趨勢再依序讀每一點() {
        // Given
        val data = makeSparklineValues(12.0, -18.0, 15.0)

        // When
        val screen = show { BLSparkline(data, summary = "近三個月獲利上升") }

        // Then
        val nodes = composeRule
            .onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.ContentDescription))
            .fetchSemanticsNodes()
        val points = listOf("1" to "NT$12", "2" to "NT$-18", "3" to "NT$15").map { (number, value) ->
            screen.string(R.string.common_general_label_point_ld, number) to value
        }
        assertEquals(
            listOf<Pair<String, String?>>("近三個月獲利上升" to null) + points,
            nodes.map { node ->
                node.config[SemanticsProperties.ContentDescription].single() to
                    node.config.getOrNull(SemanticsProperties.StateDescription)
            },
        )
        val positions = nodes.drop(1).map { it.positionInRoot.x }
        assertEquals(positions.distinct().sorted(), positions, "資料點沒有依圖上的順序由左到右")
    }

    /** 驗證走勢圖只有一個資料點而沒有畫線時，只朗讀說明 */
    @Test
    fun sparkline_只有一個資料點_只朗讀說明() {
        // Given／When
        show { BLSparkline(makeSparklineValues(12.0), summary = "還沒有足夠的資料") }

        // Then
        composeRule.onNode(hasContentDescription("還沒有足夠的資料")).assertIsDisplayed()
        composeRule.onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.StateDescription)).assertCountEquals(0)
    }

    // spectra-scenario: android-app / Reading the heatmap with TalkBack
    // spectra-scenario: assistive-element-grouping / Heatmap cell announces weekday and week
    // spectra-scenario: assistive-element-grouping / Empty heatmap cells are skipped
    // spectra-scenario: assistive-element-grouping / Heatmap provides an overall summary
    /** 驗證熱度圖只朗讀有訂單的格子，內容是星期、週次與筆數，摘要說明週數與單日最高的筆數 */
    @Test
    fun heatmap_部分日期有訂單_只朗讀有訂單的格子與摘要() {
        // Given／When
        val screen = show { BLHeatmap(heatmapValues, maxCount = 5, weekdayLabels) }

        // Then
        val resources = screen.activity.resources
        val stateDescriptions = composeRule
            .onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.StateDescription))
            .fetchSemanticsNodes()
            .associate { node ->
                node.config[SemanticsProperties.ContentDescription].single() to
                    node.config[SemanticsProperties.StateDescription]
            }
        val expected = mapOf(
            screen.string(R.string.insights_chart_accessibility_weekday_week, "一", 1) to
                resources.getQuantityString(R.plurals.insights_chart_accessibility_order_count, 1, "1"),
            screen.string(R.string.insights_chart_accessibility_weekday_week, "日", 8) to
                resources.getQuantityString(R.plurals.insights_chart_accessibility_order_count, 5, "5"),
        )
        assertEquals(expected, stateDescriptions)
        val summary =
            resources.getQuantityString(R.plurals.insights_chart_accessibility_heatmap_summary, 5, 8, "5")
        composeRule.onNode(hasContentDescription(summary)).assertIsDisplayed()
    }

    /** 驗證字級兩倍時熱度圖可以捲動，一開始停在本週，星期仍在畫面上 */
    @Test
    fun heatmap_字級兩倍_一開始顯示本週() {
        // Given／When
        val screen = show(fontScale = 2f) {
            BLHeatmap(heatmapValues, maxCount = 5, weekdayLabels, Modifier.width(CHART_WIDTH))
        }

        // Then
        val firstWeek = screen.string(R.string.insights_chart_accessibility_weekday_week, "一", 1)
        val currentWeek = screen.string(R.string.insights_chart_accessibility_weekday_week, "日", 8)
        composeRule.onNode(hasContentDescription(currentWeek)).assertIsDisplayed()
        composeRule.onNode(hasContentDescription(firstWeek)).assertIsNotDisplayed()
        composeRule.onNode(hasContentDescription(firstWeek)).performScrollTo().assertIsDisplayed()
        weekdayLabels.forEach { composeRule.onNodeWithText(it, useUnmergedTree = true).assertIsDisplayed() }
    }

    /** 驗證可以捲動的長條圖一開始顯示最新的資料，換成另一段期間時也回到最新的資料 */
    @Test
    fun barChart_可以捲動_一開始與換期間後都顯示最新的資料() {
        // Given
        var month by mutableStateOf(4)
        show { BLBarChart(makeDailyBars(month), Modifier.width(CHART_WIDTH), isScrollEnabled = true) }
        findDatum("4/30", "NT$30").assertIsDisplayed()
        findDatum("4/1", "NT$1").assertIsNotDisplayed()
        findDatum("4/1", "NT$1").performScrollTo().assertIsDisplayed()

        // When
        composeRule.runOnUiThread { month = 5 }

        // Then
        findDatum("5/30", "NT$30").assertIsDisplayed()
        findDatum("5/1", "NT$1").assertIsNotDisplayed()
    }

    /** 驗證字級兩倍時長條圖不捲動，每一條都在畫面上而且仍然可以朗讀 */
    @Test
    fun barChart_字級兩倍_不捲動而且每一條都讀得到() {
        // Given／When
        show(fontScale = 2f) { BLBarChart(makeDailyBars(4), Modifier.width(CHART_WIDTH), isScrollEnabled = true) }

        // Then
        makeDailyBars(4).forEach { findDatum(it.label, it.valueDescription).assertIsDisplayed() }
        composeRule
            .onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.HorizontalScrollAxisRange))
            .assertCountEquals(0)
    }

    // spectra-scenario: dynamic-type-adaptation / Donut chart center text stays within the inner circle
    /** 驗證字級兩倍時圓環跟著放大，標題與數值移到圓環下方完整顯示，不擠在內圈 */
    @Test
    fun donutChart_字級兩倍_標題與數值在圓環下方完整顯示() {
        // Given／When
        val screen = show(fontScale = 2f) {
            BLDonutChart(
                centerTitle = "總支出",
                centerValue = "NT$1,482,000",
                segments = listOf(makeSegment("cost", "商品成本", amount = 1_482_000.0)),
            )
        }
        val summary = screen.activity.resources.getQuantityString(
            R.plurals.common_ui_accessibility_donut_chart_summary,
            1,
            1,
            "商品成本",
            describe(1_482_000.0),
        )
        val ring = composeRule.onNode(hasContentDescription(summary)).fetchSemanticsNode()

        // Then
        val standardDiameter = with(composeRule.density) { STANDARD_DONUT_DIAMETER.roundToPx() }
        assertTrue(ring.size.width > standardDiameter, "圓環沒有放大")
        screen.assertNotTruncated("總支出")
        screen.assertNotTruncated("NT$1,482,000")
        assertTrue(screen.bounds("總支出").top >= ring.boundsInRoot.bottom, "標題沒有移到圓環下方")
    }

    // spectra-scenario: dynamic-type-adaptation / Heatmap cell accommodates its numeral
    /** 驗證字級兩倍時熱度圖格子裡三位數的筆數沒有被裁切 */
    @Test
    fun heatmap_字級兩倍_格子裡的筆數完整顯示() {
        // Given／When
        val screen = show(fontScale = 2f) {
            BLHeatmap(
                values = listOf(HeatmapValue(week = 7, weekday = 6, count = 128)),
                maxCount = 128,
                weekdayLabels = weekdayLabels,
                modifier = Modifier.width(CHART_WIDTH),
            )
        }

        // Then
        screen.assertNotTruncated("128")
    }

    /**
     * 顯示一張圖表
     *
     * @param fontScale 字級的倍率
     * @param content 圖表
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun show(fontScale: Float = 1f, content: @Composable () -> Unit): ScreenDriver {
        val host = TestContentHost {
            DeviceConfigurationOverride(DeviceConfigurationOverride.FontScale(fontScale)) { LKTheme { content() } }
        }
        openedHost = host
        return host.launch(composeRule).also { openedScreen = it }
    }

    /**
     * 找出一筆可以個別朗讀的資料
     *
     * @param label 朗讀的名稱
     * @param valueDescription 朗讀的數值
     * @return 唯一的一筆
     */
    private fun findDatum(label: String, valueDescription: String): SemanticsNodeInteraction =
        composeRule.onNode(hasContentDescription(label) and hasStateDescription(valueDescription))

    /**
     * 建立走勢圖的資料點
     *
     * @param amounts 由舊到新的金額
     * @return 朗讀新台幣金額的資料點
     */
    private fun makeSparklineValues(vararg amounts: Double): List<SparklineValue> =
        amounts.map { SparklineValue(it, describe(it)) }

    /**
     * 建立圈狀圖的一段
     *
     * @param id 識別碼
     * @param label 名稱
     * @param amount 金額
     * @return 強調色的區段
     */
    @Composable
    private fun makeSegment(
        id: String,
        label: String,
        amount: Double,
    ) = DonutSegment(id, label, amount, LedgerPalette.current.accent, describe(amount))

    /**
     * 朗讀的金額
     *
     * @param amount 金額
     * @return 沒有小數的新台幣金額
     */
    private fun describe(amount: Double): String = "NT$${amount.toInt()}"

    /**
     * 建立一個月每天的資料
     *
     * @param month 月份
     * @return 30 天的資料，數值和日期相同
     */
    private fun makeDailyBars(month: Int): List<BarChartValue> =
        (1..30).map { day -> BarChartValue("$month/$day", day.toDouble(), describe(day.toDouble())) }

    /** 測試共用的資料 */
    private companion object {

        /** 辨識圖表的標籤 */
        const val CHART_TAG = "chart"

        /** 和模擬器大小無關的寬度，一次放得下 7 筆可以捲動的長條 */
        val CHART_WIDTH = 320.dp

        /** 標準字級時圈狀圖的直徑 */
        val STANDARD_DONUT_DIAMETER = 150.dp

        /** 最早一週的週一與本週的週日有訂單 */
        val heatmapValues = listOf(
            HeatmapValue(week = 0, weekday = 0, count = 1),
            HeatmapValue(week = 7, weekday = 6, count = 5),
        )

        /** 由週一到週日的星期縮寫 */
        val weekdayLabels = listOf("一", "二", "三", "四", "五", "六", "日")
    }
}
