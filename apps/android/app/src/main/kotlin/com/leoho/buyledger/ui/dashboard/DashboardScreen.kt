package com.leoho.buyledger.ui.dashboard

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.presentation.dashboard.DashboardContent
import com.leoho.buyledger.shared.presentation.dashboard.DashboardGoal
import com.leoho.buyledger.shared.presentation.dashboard.DashboardIntent
import com.leoho.buyledger.shared.presentation.dashboard.DashboardMonth
import com.leoho.buyledger.shared.presentation.dashboard.OngoingCampaignItem
import com.leoho.buyledger.shared.presentation.dashboard.RecentOrderItem
import com.leoho.buyledger.ui.designsystem.BLCenteredContent
import com.leoho.buyledger.ui.designsystem.BLDelayedSpinner
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLLoadFailure
import com.leoho.buyledger.ui.designsystem.BLScreen
import com.leoho.buyledger.ui.designsystem.BLSkeletonBlock
import com.leoho.buyledger.ui.designsystem.chart.ChartDefaults
import com.leoho.buyledger.ui.designsystem.chart.scaledWithFont
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatDate
import com.leoho.buyledger.ui.format.zoneIdOrNull
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKButton
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId
import java.time.ZoneOffset

/** 讀取中 KPI 卡佔位的高度 */
private val kpiSkeletonHeight = LKSpacing.spacing64 + LKSpacing.spacing24

/** 讀取中訂單清單佔位的高度 */
private val listSkeletonHeight = LKSpacing.spacing48 * 5

/** 還沒有訂單時插圖圓形的直徑 */
private val onboardingCircleSize = LKSpacing.spacing64 * 2 + LKSpacing.spacing4

/** 還沒有訂單時插圖圖示的大小 */
private val onboardingIconSize = LKSpacing.spacing48 + LKSpacing.spacing8

/**
 * 總覽：本月摘要、進行中的開團與最近的訂單
 *
 * @param content 要顯示的內容
 * @param timeZone 顯示訂單日期的時區；標題的日期使用計算當時的時區
 * @param onIntent 送出畫面的意圖
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun DashboardScreen(
    content: DashboardContent,
    timeZone: ZoneId,
    onIntent: (DashboardIntent) -> Unit,
    modifier: Modifier = Modifier,
) {
    BLScreen(title = stringResource(R.string.dashboard_overview_title_overview), modifier = modifier) { padding ->
        when (content) {
            DashboardContent.Loading -> DashboardLoading(padding)

            DashboardContent.Failed -> BLCenteredContent(padding) {
                BLLoadFailure(
                    title = stringResource(R.string.common_ui_label_unable_load),
                    message = stringResource(R.string.orders_general_message_orders_load_failed),
                    onRetry = { onIntent(DashboardIntent.RetryRequested) },
                )
            }

            DashboardContent.Onboarding -> BLCenteredContent(padding) {
                DashboardOnboarding(onCreateOrder = { onIntent(DashboardIntent.NewOrderTapped) })
            }

            is DashboardContent.Overview -> DashboardOverview(content, timeZone, padding, onIntent)
        }
    }
}

/**
 * 有訂單時的統計，依序是日期、本月摘要、進行中的開團與最近的訂單
 *
 * @param overview 統計的結果
 * @param timeZone 顯示訂單日期的時區
 * @param contentPadding 避開標題列與系統列的距離
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun DashboardOverview(
    overview: DashboardContent.Overview,
    timeZone: ZoneId,
    contentPadding: PaddingValues,
    onIntent: (DashboardIntent) -> Unit,
) {
    Box(
        modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(contentPadding),
        contentAlignment = Alignment.TopCenter,
    ) {
        Column(
            modifier = Modifier.widthIn(max = LKSize.contentMax).fillMaxWidth().padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16),
        ) {
            Text(
                text = formatDate(
                    epochMillis = overview.calculatedAtEpochMillis,
                    style = DateStyle.OVERVIEW,
                    timeZone = zoneIdOrNull(overview.timeZoneId),
                    locale = currentLocale,
                ),
                color = LKTheme.colors.textSecondary,
                style = LKTheme.typography.footnote.copy(fontWeight = FontWeight.Medium),
            )
            Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
                DashboardHeroCard(overview.month, overview.profitTrend, overview.goal)
                DashboardKpiGrid(overview.month, overview.activeOrderCount)
            }
            if (overview.ongoingCampaigns.isNotEmpty()) {
                DashboardCampaignsSection(
                    campaigns = overview.ongoingCampaigns,
                    onSelect = { onIntent(DashboardIntent.CampaignTapped(it)) },
                )
            }
            DashboardRecentOrdersSection(
                orders = overview.recentOrders,
                timeZone = timeZone,
                onViewAll = { onIntent(DashboardIntent.AllOrdersTapped) },
            )
        }
    }
}

/**
 * 第一次讀取時的佔位，排列和統計相同，朗讀成一個「載入中」；超出畫面的部分不能捲動
 *
 * @param contentPadding 避開標題列與系統列的距離
 */
@Composable
private fun DashboardLoading(contentPadding: PaddingValues) {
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
            BLSkeletonBlock(ChartDefaults.barChartHeight)
            DashboardKpiRows { _, tileModifier -> BLSkeletonBlock(kpiSkeletonHeight, tileModifier) }
            BLSkeletonBlock(listSkeletonHeight)
        }
        BLDelayedSpinner(Modifier.align(Alignment.Center))
    }
}

/**
 * 還沒有任何訂單時的說明與建立第一筆的按鈕
 *
 * @param onCreateOrder 使用者要建立第一筆訂單
 */
@Composable
private fun DashboardOnboarding(onCreateOrder: () -> Unit) {
    Column(
        modifier = Modifier.padding(horizontal = LKSpacing.spacing32, vertical = LKSpacing.spacing64),
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(
            modifier = Modifier
                .size(onboardingCircleSize.scaledWithFont())
                .background(LKTheme.colors.brand, LKShapes.pill),
            contentAlignment = Alignment.Center,
        ) {
            // 只是裝飾，下方的文字已經說明
            Icon(
                imageVector = BLIcons.Package,
                contentDescription = null,
                modifier = Modifier.size(onboardingIconSize.scaledWithFont()),
                tint = LKTheme.colors.textOnBrand,
            )
        }
        Column(
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text(
                text = stringResource(R.string.dashboard_overview_label_welcome_buyledger),
                modifier = Modifier.semantics { heading() },
                color = LKTheme.colors.textPrimary,
                textAlign = TextAlign.Center,
                style = LKTheme.typography.title1.copy(fontWeight = FontWeight.Bold),
            )
            Text(
                text = stringResource(R.string.dashboard_overview_message_there_orders_yet),
                color = LKTheme.colors.textSecondary,
                textAlign = TextAlign.Center,
                style = LKTheme.typography.subhead,
            )
        }
        LKButton(
            label = stringResource(R.string.dashboard_overview_label_create_first_order),
            onClick = onCreateOrder,
            icon = LKIcons.Plus,
        )
    }
}

/** 預覽使用的本月金額 */
internal val previewDashboardMonth = DashboardMonth(
    revenue = "53780",
    cost = "41260",
    profit = "12520",
    margin = "0.2328",
    orderCount = 8,
    revenueChange = "0.182",
    costChange = "-0.054",
    profitChange = "0.246",
    marginChange = null,
)

/** 預覽使用的月獲利走勢 */
internal val previewProfitTrend = listOf(4_200.0, 6_800.0, 5_100.0, 9_400.0, 8_600.0, 12_520.0)

/** 預覽使用的進行中開團 */
internal val previewOngoingCampaigns = listOf(
    OngoingCampaignItem(
        id = "campaign-1",
        name = "四月韓國美妝團",
        orderCount = 12,
        receivables = "38600",
        receivedAmount = "21400",
        receivedRatio = 0.55,
        arrivedCount = 5,
        expectedArrivalCount = 12,
        arrivalRatio = 0.42,
    ),
    OngoingCampaignItem(
        id = "campaign-2",
        name = "東京零食",
        orderCount = 0,
        receivables = "0",
        receivedAmount = "0",
        receivedRatio = 0.0,
        arrivedCount = 0,
        expectedArrivalCount = 0,
        arrivalRatio = 0.0,
    ),
)

/** 預覽使用的最近訂單 */
internal val previewRecentOrders = listOf(
    RecentOrderItem(
        id = "order-1",
        customerName = "林書宇",
        status = OrderStatus.SHIPPING,
        orderedAtEpochMillis = 0,
        itemSummary = "Tamburins 香水 Chamo 50ml x1",
        categories = listOf("美妝"),
        revenue = "11800",
        profit = "2374.62",
    ),
    RecentOrderItem(
        id = "order-2",
        customerName = "Mika 周",
        status = OrderStatus.PURCHASED,
        orderedAtEpochMillis = 0,
        itemSummary = null,
        categories = emptyList(),
        revenue = "4980",
        profit = "-120",
    ),
)

/** 有訂單的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun DashboardScreenPreview() {
    val overview = DashboardContent.Overview(
        calculatedAtEpochMillis = 0,
        timeZoneId = ZoneOffset.UTC.id,
        month = previewDashboardMonth,
        activeOrderCount = 5,
        goal = DashboardGoal(amount = "50000", progress = 0.25, percent = 25),
        profitTrend = previewProfitTrend,
        ongoingCampaigns = previewOngoingCampaigns,
        recentOrders = previewRecentOrders,
    )
    LKTheme { DashboardScreen(overview, ZoneOffset.UTC, onIntent = {}) }
}

/** 還沒有訂單的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun DashboardScreenOnboardingPreview() {
    LKTheme { DashboardScreen(DashboardContent.Onboarding, ZoneOffset.UTC, onIntent = {}) }
}

/** 讀取中的預覽 */
@PreviewLightDark
@Composable
internal fun DashboardScreenLoadingPreview() {
    LKTheme { DashboardScreen(DashboardContent.Loading, ZoneOffset.UTC, onIntent = {}) }
}

/** 讀取失敗的預覽 */
@PreviewLightDark
@Composable
internal fun DashboardScreenFailedPreview() {
    LKTheme { DashboardScreen(DashboardContent.Failed, ZoneOffset.UTC, onIntent = {}) }
}
