package com.leoho.buyledger.ui.dashboard

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.dashboard.DashboardGoal
import com.leoho.buyledger.shared.presentation.dashboard.DashboardMonth
import com.leoho.buyledger.ui.designsystem.BLAmountText
import com.leoho.buyledger.ui.designsystem.BLHeroCard
import com.leoho.buyledger.ui.designsystem.BLTintedProgress
import com.leoho.buyledger.ui.designsystem.LedgerPalette
import com.leoho.buyledger.ui.designsystem.chart.BLSparkline
import com.leoho.buyledger.ui.designsystem.chart.ChartDefaults
import com.leoho.buyledger.ui.designsystem.chart.SparklineValue
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.AmountSign
import com.leoho.buyledger.ui.format.MonthOverMonthStyle
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatCount
import com.leoho.buyledger.ui.format.formatGoalProgress
import com.leoho.buyledger.ui.format.formatMonthOverMonth
import com.leoho.buyledger.ui.format.formatTwd
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 漸層底色上的進度條底色，是白色的這個比例 */
private const val HERO_TRACK_ALPHA = 0.25f

/** 月獲利走勢由最早到最近的方向 */
internal enum class ProfitTrendDirection {

    /** 最近的獲利比較高 */
    UP,

    /** 最近的獲利比較低 */
    DOWN,

    /** 頭尾相同 */
    FLAT,
}

/**
 * 判斷月獲利走勢的方向
 *
 * @param trend 由舊到新的淨獲利
 * @return 比較第一個與最後一個的結果；少於兩個時沒有走勢，是 `null`
 */
internal fun profitTrendDirection(trend: List<Double>): ProfitTrendDirection? = when {
    trend.size < 2 -> null
    trend.last() > trend.first() -> ProfitTrendDirection.UP
    trend.last() < trend.first() -> ProfitTrendDirection.DOWN
    else -> ProfitTrendDirection.FLAT
}

/**
 * 總覽最上面的卡片：本月淨獲利、近 12 個月的走勢與月目標
 *
 * @param month 本月的金額與筆數
 * @param profitTrend 由舊到新的淨獲利
 * @param goal 月目標與進度；沒有設定目標時為 `null`，不顯示進度
 * @param modifier 套用在整張卡片的 modifier
 */
@Composable
internal fun DashboardHeroCard(
    month: DashboardMonth,
    profitTrend: List<Double>,
    goal: DashboardGoal?,
    modifier: Modifier = Modifier,
) {
    val locale = currentLocale
    BLHeroCard(modifier) {
        ProfitSummary(month)
        BLSparkline(
            data = profitTrend.map { SparklineValue(it, formatTwd(it, locale)) },
            summary = trendSummary(profitTrend),
            modifier = Modifier.padding(vertical = LKSpacing.spacing4),
            color = LedgerPalette.current.onHero,
            height = ChartDefaults.heroSparklineHeight,
        )
        if (goal != null) GoalProgress(goal)
    }
}

/**
 * 本月淨獲利、和上月的比較與訂單筆數，朗讀成一個元素
 *
 * @param month 本月的金額與筆數
 */
@Composable
private fun ProfitSummary(month: DashboardMonth) {
    val profit = formatTwd(month.profit, currentLocale, AmountSign.EXCEPT_ZERO)
    val change = formatMonthOverMonth(month.profitChange, MonthOverMonthStyle.ARROW_PERCENT)
    val orderCount = pluralStringResource(
        R.plurals.dashboard_overview_label_order_count,
        month.orderCount,
        formatCount(month.orderCount),
    )
    val typography = LKTheme.typography
    Column(
        modifier = Modifier.semantics(mergeDescendants = true) { stateDescription = profit },
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
    ) {
        Text(
            text = stringResource(R.string.dashboard_overview_label_month_net),
            style = typography.footnote.copy(fontWeight = FontWeight.Medium),
        )
        BLAmountText(
            text = profit,
            // 由整塊的狀態朗讀
            modifier = Modifier.clearAndSetSemantics {},
            style = typography.display.copy(fontWeight = FontWeight.Bold),
            color = LedgerPalette.current.onHero,
        )
        if (usesStackedLayout()) {
            Text(change, style = typography.footnote)
            Text(orderCount, style = typography.footnote)
        } else {
            Row(horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
                Text(change, Modifier.alignByBaseline(), style = typography.footnote)
                Text("·", Modifier.alignByBaseline().clearAndSetSemantics {}, style = typography.footnote)
                Text(orderCount, Modifier.alignByBaseline(), style = typography.footnote)
            }
        }
    }
}

/**
 * 月目標的進度條與百分比；字級放大時文字移到進度條下方
 *
 * @param goal 月目標與進度
 */
@Composable
private fun GoalProgress(goal: DashboardGoal) {
    val text = formatGoalProgress(goal.percent, goal.amount, currentLocale)
    val style = LKTheme.typography.labelSm
    if (usesStackedLayout()) {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4)) {
            GoalBar(goal.progress)
            Text(text, style = style)
        }
    } else {
        Row(
            horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            GoalBar(goal.progress, Modifier.weight(1f))
            Text(text, style = style)
        }
    }
}

/**
 * 漸層底色上的進度條，深色模式也是白色
 *
 * @param progress 0 到 1 的進度
 * @param modifier 套用在進度條的 modifier
 */
@Composable
private fun GoalBar(progress: Double, modifier: Modifier = Modifier) {
    val color = LedgerPalette.current.onHero
    BLTintedProgress(
        value = progress.toFloat(),
        tint = color,
        modifier = modifier,
        track = color.copy(alpha = HERO_TRACK_ALPHA),
    )
}

/**
 * 走勢圖朗讀的摘要：月數、方向與最低最高的金額
 *
 * @param trend 由舊到新的淨獲利
 * @return 摘要；少於兩個月時說明還沒有資料
 */
@Composable
private fun trendSummary(trend: List<Double>): String {
    val direction = profitTrendDirection(trend)
        ?: return stringResource(R.string.dashboard_overview_label_monthly_profit_trend_empty)
    val summaryId = when (direction) {
        ProfitTrendDirection.UP -> R.string.dashboard_overview_accessibility_trend_up
        ProfitTrendDirection.DOWN -> R.string.dashboard_overview_accessibility_trend_down
        ProfitTrendDirection.FLAT -> R.string.dashboard_overview_accessibility_trend_flat
    }
    val locale = currentLocale
    return stringResource(summaryId, trend.size, formatTwd(trend.min(), locale), formatTwd(trend.max(), locale))
}

/** 有目標與沒有目標的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun DashboardHeroCardPreview() {
    LKTheme {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
            DashboardHeroCard(
                month = previewDashboardMonth,
                profitTrend = previewProfitTrend,
                goal = DashboardGoal(amount = "50000", progress = 0.42, percent = 42),
            )
            DashboardHeroCard(
                month = previewDashboardMonth.copy(profit = "-820", profitChange = null),
                profitTrend = emptyList(),
                goal = null,
            )
        }
    }
}
