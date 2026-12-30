package com.leoho.buyledger.ui.insights

import androidx.annotation.StringRes
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.insights.InsightsCampaignRankItem
import com.leoho.buyledger.shared.presentation.insights.InsightsCategoryItem
import com.leoho.buyledger.shared.presentation.insights.InsightsContent
import com.leoho.buyledger.shared.presentation.insights.InsightsCostItem
import com.leoho.buyledger.shared.presentation.insights.InsightsCostKind
import com.leoho.buyledger.shared.presentation.insights.InsightsHeatmapCell
import com.leoho.buyledger.shared.presentation.insights.InsightsIntent
import com.leoho.buyledger.shared.presentation.insights.InsightsOrderHeatmap
import com.leoho.buyledger.shared.presentation.insights.InsightsRange
import com.leoho.buyledger.shared.presentation.insights.InsightsState
import com.leoho.buyledger.shared.presentation.insights.InsightsTrendItem
import com.leoho.buyledger.ui.designsystem.BLCenteredContent
import com.leoho.buyledger.ui.designsystem.BLDelayedSpinner
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLLoadFailure
import com.leoho.buyledger.ui.designsystem.BLScreen
import com.leoho.buyledger.ui.designsystem.BLSkeletonBlock
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKEmptyState
import io.github.leoho0722.leokit.components.LKSegmentedControl
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 讀取中走勢卡佔位的高度 */
private val trendSkeletonHeight = LKSpacing.spacing40 * 7

/** 讀取中排行與成本卡佔位的高度 */
private val rankingSkeletonHeight = LKSpacing.spacing20 * 11

/** 讀取中走勢卡下方佔位的張數 */
private const val RANKING_SKELETON_COUNT = 3

/**
 * 分析：期間的走勢、類別排行、成本結構、開團排行與下單熱度
 *
 * @param state 選擇的期間與要顯示的內容
 * @param onIntent 送出畫面的意圖
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun InsightsScreen(
    state: InsightsState,
    onIntent: (InsightsIntent) -> Unit,
    modifier: Modifier = Modifier,
) {
    BLScreen(title = stringResource(R.string.orders_filter_title_insights), modifier = modifier) { padding ->
        when (val content = state.content) {
            InsightsContent.Loading -> InsightsLoading(padding)

            InsightsContent.Failed -> BLCenteredContent(padding) {
                BLLoadFailure(
                    title = stringResource(R.string.common_ui_label_unable_load),
                    message = stringResource(R.string.orders_general_message_orders_load_failed),
                    onRetry = { onIntent(InsightsIntent.RetryRequested) },
                )
            }

            InsightsContent.Empty -> BLCenteredContent(padding) {
                LKEmptyState(
                    title = stringResource(R.string.insights_chart_label_not_enough_data_for_insights),
                    message = stringResource(R.string.insights_chart_message_add_few_orders),
                    icon = BLIcons.BarChart,
                )
            }

            is InsightsContent.Analytics -> InsightsAnalytics(state.selectedRange, content, padding, onIntent)
        }
    }
}

/**
 * 有訂單時的統計
 *
 * @param selectedRange 使用者選擇的期間，選擇後立刻改變
 * @param analytics 統計的結果
 * @param contentPadding 避開標題列與系統列的距離
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun InsightsAnalytics(
    selectedRange: InsightsRange,
    analytics: InsightsContent.Analytics,
    contentPadding: PaddingValues,
    onIntent: (InsightsIntent) -> Unit,
) {
    Box(
        modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(contentPadding),
        contentAlignment = Alignment.TopCenter,
    ) {
        Column(
            modifier = Modifier.widthIn(max = LKSize.contentMax).fillMaxWidth().padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16),
        ) {
            LKSegmentedControl(
                labels = InsightsRange.entries.map { stringResource(it.titleId) },
                selectedIndex = selectedRange.ordinal,
                onSelect = { onIntent(InsightsIntent.RangeSelected(InsightsRange.entries[it])) },
                contentDescription = stringResource(R.string.orders_list_label_period),
            )
            InsightsTrendCard(analytics.range, analytics.trend, analytics.totalProfit, analytics.profitChange)
            InsightsCategoryCard(analytics.categories, onSelect = { onIntent(InsightsIntent.CategoryTapped(it)) })
            InsightsCostCard(analytics.costSegments, analytics.totalCost)
            if (analytics.campaignRanks.isNotEmpty()) {
                InsightsCampaignCard(
                    ranks = analytics.campaignRanks,
                    onSelect = { onIntent(InsightsIntent.CampaignTapped(it)) },
                )
            }
            InsightsHeatmapCard(analytics.heatmap)
        }
    }
}

/**
 * 第一次讀取時的佔位，朗讀成一個「載入中」；超出畫面的部分不能捲動
 *
 * @param contentPadding 避開標題列與系統列的距離
 */
@Composable
private fun InsightsLoading(contentPadding: PaddingValues) {
    val description = stringResource(R.string.common_action_label_loading)
    Box(
        modifier = Modifier
            .fillMaxSize()
            .padding(contentPadding)
            .clearAndSetSemantics { contentDescription = description },
        contentAlignment = Alignment.TopCenter,
    ) {
        Column(
            modifier = Modifier.widthIn(max = LKSize.contentMax).fillMaxWidth().padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16),
        ) {
            BLSkeletonBlock(LKSize.controlHSm)
            BLSkeletonBlock(trendSkeletonHeight)
            repeat(RANKING_SKELETON_COUNT) { BLSkeletonBlock(rankingSkeletonHeight) }
        }
        BLDelayedSpinner(Modifier.align(Alignment.Center))
    }
}

/** 期間選項的名稱 */
@get:StringRes
private val InsightsRange.titleId: Int
    get() = when (this) {
        InsightsRange.THIRTY_DAYS -> R.string.insights_chart_label_thirty_days
        InsightsRange.SIX_MONTHS -> R.string.insights_chart_label_six_months
        InsightsRange.TWELVE_MONTHS -> R.string.dashboard_overview_label_twelve_months
    }

/** 預覽使用的走勢 */
internal val previewTrend = listOf(
    InsightsTrendItem("2025/11", "1200"),
    InsightsTrendItem("2025/12", "-300"),
    InsightsTrendItem("2026/01", "900"),
    InsightsTrendItem("2026/02", "1900"),
    InsightsTrendItem("2026/03", "0"),
    InsightsTrendItem("2026/04", "2200"),
)

/** 預覽使用的類別 */
internal val previewCategories = listOf(
    InsightsCategoryItem("美妝保養", profit = "8600", ratio = 1.0),
    InsightsCategoryItem("服飾配件", profit = "5200", ratio = 0.6),
    InsightsCategoryItem("aespa Lemonade QQ 音樂限定禮包", profit = "1900", ratio = 0.22),
)

/** 預覽使用的開團排行 */
internal val previewCampaignRanks = listOf(
    InsightsCampaignRankItem("campaign-1", rank = 1, campaignName = "日韓美妝團", profit = "12800", ratio = 1.0),
    InsightsCampaignRankItem("campaign-2", rank = 2, campaignName = "東京零食團", profit = "7900", ratio = 0.62),
)

/** 預覽使用的成本 */
internal val previewCostSegments = listOf(
    InsightsCostItem(InsightsCostKind.ItemCost, amount = "12000"),
    InsightsCostItem(InsightsCostKind.DomesticShipping, amount = "1500"),
    InsightsCostItem(InsightsCostKind.Fee("包材費"), amount = "900"),
)

/** 預覽使用的下單筆數 */
internal val previewHeatmap = InsightsOrderHeatmap(
    cells = listOf(
        InsightsHeatmapCell(week = 4, weekday = 5, orderCount = 5),
        InsightsHeatmapCell(week = 6, weekday = 4, orderCount = 2),
        InsightsHeatmapCell(week = 7, weekday = 0, orderCount = 3),
    ),
    maxCount = 5,
)

/** 有訂單的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun InsightsScreenPreview() {
    val analytics = InsightsContent.Analytics(
        range = InsightsRange.SIX_MONTHS,
        trend = previewTrend,
        totalProfit = "5900",
        profitChange = "0.185",
        categories = previewCategories,
        costSegments = previewCostSegments,
        totalCost = "14400",
        campaignRanks = previewCampaignRanks,
        heatmap = previewHeatmap,
    )
    LKTheme { InsightsScreen(InsightsState(InsightsRange.SIX_MONTHS, analytics), onIntent = {}) }
}

/** 沒有訂單的預覽 */
@PreviewLightDark
@Composable
internal fun InsightsScreenEmptyPreview() {
    LKTheme { InsightsScreen(InsightsState(InsightsRange.TWELVE_MONTHS, InsightsContent.Empty), onIntent = {}) }
}

/** 讀取中的預覽 */
@PreviewLightDark
@Composable
internal fun InsightsScreenLoadingPreview() {
    LKTheme { InsightsScreen(InsightsState(InsightsRange.TWELVE_MONTHS, InsightsContent.Loading), onIntent = {}) }
}

/** 讀取失敗的預覽 */
@PreviewLightDark
@Composable
internal fun InsightsScreenFailedPreview() {
    LKTheme { InsightsScreen(InsightsState(InsightsRange.TWELVE_MONTHS, InsightsContent.Failed), onIntent = {}) }
}
