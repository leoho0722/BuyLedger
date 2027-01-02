package com.leoho.buyledger.ui.insights

import androidx.annotation.StringRes
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.insights.InsightsRange
import com.leoho.buyledger.shared.presentation.insights.InsightsTrendItem
import com.leoho.buyledger.ui.designsystem.BLAmountText
import com.leoho.buyledger.ui.designsystem.chart.BLBarChart
import com.leoho.buyledger.ui.designsystem.chart.BarChartValue
import com.leoho.buyledger.ui.designsystem.chart.ChartDefaults
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatTrendPercent
import com.leoho.buyledger.ui.format.formatTwd
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKCard
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.util.Locale

/**
 * 期間的淨獲利、和上一個期間的比較，以及走勢長條圖
 *
 * @param range 統計採用的期間；剛改選期間、還沒算完時，標題仍和數字一致
 * @param trend 走勢圖的每一段，由舊到新
 * @param totalProfit 期間內的淨獲利
 * @param profitChange 相對上一個等長期間的成長率；沒有可以比較的期間時為 `null`
 * @param modifier 套用在整張卡片的 modifier
 */
@Composable
internal fun InsightsTrendCard(
    range: InsightsRange,
    trend: List<InsightsTrendItem>,
    totalProfit: String,
    profitChange: String?,
    modifier: Modifier = Modifier,
) {
    val locale = currentLocale
    val bars = remember(trend, locale) { trendBars(trend, locale) }
    LKCard(modifier.fillMaxWidth()) {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
            if (usesStackedLayout()) {
                Column {
                    TrendTitle(range)
                    ProfitChange(profitChange)
                }
            } else {
                Row(horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
                    TrendTitle(range, Modifier.weight(1f).alignByBaseline())
                    ProfitChange(profitChange, Modifier.alignByBaseline())
                }
            }
            BLAmountText(
                text = formatTwd(totalProfit, locale),
                style = LKTheme.typography.title1.copy(fontWeight = FontWeight.Bold),
                color = LKTheme.colors.textPrimary,
            )
            BLBarChart(bars, height = ChartDefaults.trendBarChartHeight, isScrollEnabled = true)
        }
    }
}

/**
 * 卡片的標題，說明統計的期間
 *
 * @param range 統計採用的期間
 * @param modifier 套用在文字的 modifier
 */
@Composable
private fun TrendTitle(range: InsightsRange, modifier: Modifier = Modifier) {
    Text(
        text = stringResource(range.trendTitleId),
        modifier = modifier,
        color = LKTheme.colors.textSecondary,
        style = LKTheme.typography.subhead.copy(fontWeight = FontWeight.Medium),
    )
}

/**
 * 相對上一個期間的成長率
 *
 * @param change 成長率；沒有可以比較的期間時為 `null`，顯示沒有對照
 * @param modifier 套用在文字的 modifier
 */
@Composable
private fun ProfitChange(change: String?, modifier: Modifier = Modifier) {
    Text(
        text = if (change == null) {
            stringResource(R.string.insights_chart_label_no_comparison)
        } else {
            formatTrendPercent(change)
        },
        modifier = modifier,
        color = changeColor(change),
        style = LKTheme.typography.label,
    )
}

/**
 * 成長率的文字色
 *
 * @param change 成長率的正規化十進位字串；沒有可以比較的期間時為 `null`
 * @return 持平與增加是成功色，減少是危險色，無法比較時是次要的文字色
 */
@Composable
private fun changeColor(change: String?): Color {
    val sign = change?.toBigDecimalOrNull()?.signum() ?: return LKTheme.colors.textSecondary
    return if (sign >= 0) LKTheme.colors.successInk else LKTheme.colors.dangerInk
}

/** 期間的卡片標題 */
@get:StringRes
private val InsightsRange.trendTitleId: Int
    get() = when (this) {
        InsightsRange.THIRTY_DAYS -> R.string.insights_chart_label_thirty_day_net_profit
        InsightsRange.SIX_MONTHS -> R.string.insights_chart_label_six_month_net_profit
        InsightsRange.TWELVE_MONTHS -> R.string.insights_chart_label_twelve_month_net_profit
    }

/**
 * 把走勢轉成長條圖的資料；讀不懂的金額不畫，不以 0 代替
 *
 * @param trend 由舊到新的走勢
 * @param locale 顯示金額的語言
 * @return 順序相同的長條
 */
internal fun trendBars(trend: List<InsightsTrendItem>, locale: Locale): List<BarChartValue> = trend.mapNotNull { item ->
    item.profit.toDoubleOrNull()?.let { BarChartValue(item.label, it, formatTwd(item.profit, locale)) }
}

/** 有比較與沒有比較的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun InsightsTrendCardPreview() {
    LKTheme {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16)) {
            InsightsTrendCard(InsightsRange.SIX_MONTHS, previewTrend, totalProfit = "5900", profitChange = "0.185")
            InsightsTrendCard(InsightsRange.THIRTY_DAYS, previewTrend, totalProfit = "5900", profitChange = null)
        }
    }
}
