package com.leoho.buyledger.ui.insights

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.insights.InsightsCostItem
import com.leoho.buyledger.shared.presentation.insights.InsightsCostKind
import com.leoho.buyledger.ui.designsystem.LedgerPalette
import com.leoho.buyledger.ui.designsystem.chart.BLDonutChart
import com.leoho.buyledger.ui.designsystem.chart.DonutSegment
import com.leoho.buyledger.ui.designsystem.chart.scaledWithFont
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatTwd
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKCard
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 全部期間的成本結構：圈狀圖與有名稱的圖例；沒有成本時只顯示說明，不畫空的圖
 *
 * @param segments 大於 0 的成本，順序固定；沒有成本時是空清單
 * @param totalCost 全部期間的總成本
 * @param modifier 套用在整張卡片的 modifier
 */
@Composable
internal fun InsightsCostCard(
    segments: List<InsightsCostItem>,
    totalCost: String,
    modifier: Modifier = Modifier,
) {
    LKCard(modifier.fillMaxWidth()) {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16)) {
            Text(
                text = stringResource(R.string.insights_chart_label_cost_structure),
                modifier = Modifier.semantics { heading() },
                color = LKTheme.colors.textPrimary,
                style = LKTheme.typography.label,
            )
            if (segments.isEmpty()) {
                Text(
                    text = stringResource(R.string.insights_chart_label_no_cost_data),
                    color = LKTheme.colors.textSecondary,
                    style = LKTheme.typography.footnote,
                )
            } else {
                CostBreakdown(segments, totalCost)
            }
        }
    }
}

/**
 * 圈狀圖與下方的圖例，由外層決定間距
 *
 * @param segments 大於 0 的成本，順序固定，至少一項
 * @param totalCost 全部期間的總成本
 */
@Composable
private fun CostBreakdown(segments: List<InsightsCostItem>, totalCost: String) {
    val locale = currentLocale
    val colors = insightsCostColors(segments.map { it.kind }, LedgerPalette.current)
    val names = segments.map { costName(it.kind) }
    BLDonutChart(
        centerTitle = stringResource(R.string.orders_detail_label_total_cost),
        centerValue = formatTwd(totalCost, locale),
        // 讀不懂的金額只列在圖例
        segments = segments.mapIndexedNotNull { index, segment ->
            segment.amount.toDoubleOrNull()?.let {
                DonutSegment(
                    id = index.toString(),
                    label = names[index],
                    value = it,
                    color = colors[index],
                    valueDescription = formatTwd(segment.amount, locale),
                )
            }
        },
        modifier = Modifier.fillMaxWidth(),
    )
    Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
        segments.forEachIndexed { index, segment ->
            CostLegendRow(names[index], formatTwd(segment.amount, locale), colors[index])
        }
    }
}

/**
 * 圖例的一列，朗讀成一個元素；字級放大時金額移到名稱下方
 *
 * @param name 成本的名稱
 * @param amount 已經格式化的金額
 * @param color 和圖上這一段相同的顏色
 */
@Composable
private fun CostLegendRow(
    name: String,
    amount: String,
    color: Color,
) {
    Row(
        modifier = Modifier.fillMaxWidth().semantics(mergeDescendants = true) {},
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(LKSpacing.spacing8.scaledWithFont()).background(color, LKShapes.pill))
        if (usesStackedLayout()) {
            Column(Modifier.weight(1f)) { CostLegendTexts(name, amount) }
        } else {
            CostLegendTexts(name, amount, Modifier.weight(1f).alignByBaseline(), Modifier.alignByBaseline())
        }
    }
}

/**
 * 圖例的名稱與金額，由外層決定左右或上下排列
 *
 * @param name 成本的名稱
 * @param amount 已經格式化的金額
 * @param nameModifier 套用在名稱的 modifier
 * @param amountModifier 套用在金額的 modifier
 */
@Composable
private fun CostLegendTexts(
    name: String,
    amount: String,
    nameModifier: Modifier = Modifier,
    amountModifier: Modifier = Modifier,
) {
    Text(name, nameModifier, color = LKTheme.colors.textSecondary, style = LKTheme.typography.caption)
    Text(amount, amountModifier, color = LKTheme.colors.textPrimary, style = LKTheme.typography.labelSm)
}

/**
 * 成本的名稱
 *
 * @param kind 成本的種類
 * @return 固定項目的名稱；費用是使用者輸入的名稱，不翻譯
 */
@Composable
private fun costName(kind: InsightsCostKind): String = when (kind) {
    InsightsCostKind.ItemCost -> stringResource(R.string.orders_detail_label_item_cost)
    InsightsCostKind.DomesticShipping -> stringResource(R.string.orders_detail_label_local_shipping)
    InsightsCostKind.InternationalShipping -> stringResource(R.string.orders_detail_label_international_shipping)
    InsightsCostKind.ForeignDomesticShipping -> stringResource(R.string.orders_detail_label_foreign_local_shipping)
    is InsightsCostKind.Fee -> kind.name
}

/**
 * 每一段成本的顏色；固定項目的顏色不變，費用依出現的順序輪流使用三種顏色
 *
 * @param kinds 成本的種類，順序和圖上相同
 * @param palette 目前主題的顏色
 * @return 順序相同的顏色
 */
internal fun insightsCostColors(kinds: List<InsightsCostKind>, palette: LedgerPalette): List<Color> {
    val feeColors = listOf(palette.orange, palette.pink, palette.yellow)
    var feeCount = 0
    return kinds.map { kind ->
        when (kind) {
            InsightsCostKind.ItemCost -> palette.accent
            InsightsCostKind.DomesticShipping -> palette.teal
            InsightsCostKind.InternationalShipping -> palette.purple
            InsightsCostKind.ForeignDomesticShipping -> palette.indigo
            is InsightsCostKind.Fee -> feeColors[feeCount++ % feeColors.size]
        }
    }
}

/** 有費用的成本結構與沒有成本的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun InsightsCostCardPreview() {
    LKTheme {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16)) {
            InsightsCostCard(previewCostSegments, totalCost = "14400")
            InsightsCostCard(segments = emptyList(), totalCost = "0")
        }
    }
}
