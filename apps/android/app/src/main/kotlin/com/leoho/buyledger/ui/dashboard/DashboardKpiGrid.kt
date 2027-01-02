package com.leoho.buyledger.ui.dashboard

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.dashboard.DashboardMonth
import com.leoho.buyledger.ui.designsystem.BLAmountText
import com.leoho.buyledger.ui.designsystem.LedgerPalette
import com.leoho.buyledger.ui.designsystem.chart.scaledWithFont
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.MonthOverMonthStyle
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatMonthOverMonth
import com.leoho.buyledger.ui.format.formatPercent
import com.leoho.buyledger.ui.format.formatTwd
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKCard
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSpacing

/** KPI 的張數 */
private const val KPI_COUNT = 4

/** 毛利率顯示的小數位數 */
private val marginFractionDigits = 1..1

/**
 * 一張 KPI 卡的內容
 *
 * @property label 名稱
 * @property value 已經格式化的數值
 * @property detail 和上月的比較或補充說明
 * @property detailColor [detail] 的顏色
 * @property tint 名稱前面圓點的顏色
 */
private data class DashboardKpi(
    val label: String,
    val value: String,
    val detail: String,
    val detailColor: Color,
    val tint: Color,
)

/**
 * 營業額、成本、毛利率與進行中訂單，順序固定
 *
 * @param month 本月的金額，以及和上月的比較
 * @param activeOrderCount 進行中的訂單筆數，不限本月；數值與說明都不加千分位
 * @param modifier 套用在整個區塊的 modifier
 */
@Composable
internal fun DashboardKpiGrid(
    month: DashboardMonth,
    activeOrderCount: Int,
    modifier: Modifier = Modifier,
) {
    val locale = currentLocale
    val palette = LedgerPalette.current
    val activeCountText = activeOrderCount.toString()
    val kpis = listOf(
        DashboardKpi(
            label = stringResource(R.string.dashboard_overview_label_revenue),
            value = formatTwd(month.revenue, locale),
            detail = formatMonthOverMonth(month.revenueChange, MonthOverMonthStyle.SIGNED_PERCENT),
            detailColor = changeColor(month.revenueChange),
            tint = palette.accent,
        ),
        DashboardKpi(
            label = stringResource(R.string.orders_detail_label_cost),
            value = formatTwd(month.cost, locale),
            detail = formatMonthOverMonth(month.costChange, MonthOverMonthStyle.SIGNED_PERCENT),
            detailColor = changeColor(month.costChange),
            tint = palette.orange,
        ),
        DashboardKpi(
            label = stringResource(R.string.orders_detail_label_gross_margin),
            value = formatPercent(month.margin, marginFractionDigits),
            detail = formatMonthOverMonth(month.marginChange, MonthOverMonthStyle.SIGNED_POINTS),
            detailColor = changeColor(month.marginChange),
            tint = palette.green,
        ),
        DashboardKpi(
            label = stringResource(R.string.dashboard_overview_label_active_orders),
            value = activeCountText,
            detail = stringResource(R.string.dashboard_overview_label_active_count_in_progress, activeCountText),
            detailColor = LKTheme.colors.textSecondary,
            tint = palette.purple,
        ),
    )
    DashboardKpiRows(modifier) { index, tileModifier -> KpiTile(kpis[index], tileModifier) }
}

/**
 * 四格的排列，平常兩欄，字級放大時一欄；讀取中的佔位也使用它，兩者的欄數才會相同
 *
 * @param modifier 套用在整個區塊的 modifier
 * @param tile 一格的內容，參數是位置，以及決定寬度與高度的 modifier
 */
@Composable
internal fun DashboardKpiRows(modifier: Modifier = Modifier, tile: @Composable (Int, Modifier) -> Unit) {
    val columnCount = if (usesStackedLayout()) 1 else 2
    Column(modifier, verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
        (0 until KPI_COUNT).chunked(columnCount).forEach { indices ->
            // 同一列的卡片和最高的一張同高
            Row(Modifier.height(IntrinsicSize.Min), horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
                indices.forEach { tile(it, Modifier.weight(1f).fillMaxHeight()) }
            }
        }
    }
}

/**
 * 一張 KPI 卡，朗讀成一個元素，數值以狀態朗讀
 *
 * @param kpi 要顯示的內容
 * @param modifier 套用在卡片的 modifier
 */
@Composable
private fun KpiTile(kpi: DashboardKpi, modifier: Modifier) {
    val typography = LKTheme.typography
    LKCard(modifier.semantics(mergeDescendants = true) { stateDescription = kpi.value }) {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4)) {
            Row(
                horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(Modifier.size(LKSpacing.spacing8.scaledWithFont()).background(kpi.tint, LKShapes.pill))
                Text(
                    text = kpi.label,
                    color = LKTheme.colors.textSecondary,
                    style = typography.footnote.copy(fontWeight = FontWeight.Medium),
                )
            }
            BLAmountText(
                text = kpi.value,
                // 由整張卡片的狀態朗讀
                modifier = Modifier.clearAndSetSemantics {},
                style = typography.title3.copy(fontWeight = FontWeight.Bold),
                color = LKTheme.colors.textPrimary,
            )
            Text(
                text = kpi.detail,
                color = kpi.detailColor,
                style = typography.caption.copy(fontWeight = FontWeight.Medium),
            )
        }
    }
}

/**
 * 變化量的文字色；成本增加也是成功色，和 iOS 相同
 *
 * @param change 變化量的正規化十進位字串；沒有可以比較的數值時為 `null`
 * @return 持平與增加是成功色，減少是危險色，無法比較時是次要的文字色
 */
@Composable
private fun changeColor(change: String?): Color {
    val sign = change?.toBigDecimalOrNull()?.signum() ?: return LKTheme.colors.textSecondary
    return if (sign >= 0) LKTheme.colors.successInk else LKTheme.colors.dangerInk
}

/** 增加、減少與無法比較的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun DashboardKpiGridPreview() {
    LKTheme { DashboardKpiGrid(previewDashboardMonth, activeOrderCount = 5) }
}
