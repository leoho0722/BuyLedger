package com.leoho.buyledger.ui.orders.detail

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
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailCostBreakdown
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailCostComponent
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailCostKind
import com.leoho.buyledger.ui.designsystem.BLAmountText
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
 * 成本拆解：圈狀圖與有名稱的圖例
 *
 * @param breakdown 總成本與大於 0 的成本項目
 */
@Composable
internal fun OrderCostBreakdownCard(breakdown: OrderDetailCostBreakdown) {
    val locale = currentLocale
    val palette = LedgerPalette.current
    val components = breakdown.components
    val names = components.map { costName(it) }
    Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
        SectionTitle(stringResource(R.string.orders_detail_label_cost_breakdown))
        LKCard(Modifier.fillMaxWidth()) {
            Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16)) {
                BLDonutChart(
                    centerTitle = stringResource(R.string.orders_detail_label_total_cost),
                    centerValue = formatTwd(breakdown.totalCost, locale),
                    // 讀不懂的金額只列在圖例
                    segments = components.mapIndexedNotNull { index, component ->
                        component.amount.toDoubleOrNull()?.let {
                            DonutSegment(
                                id = component.identifier,
                                label = names[index],
                                value = it,
                                color = orderCostColor(component, palette),
                                valueDescription = formatTwd(component.amount, locale),
                            )
                        }
                    },
                    modifier = Modifier.fillMaxWidth(),
                )
                Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
                    components.forEachIndexed { index, component ->
                        CostLegendRow(
                            name = names[index],
                            amount = formatTwd(component.amount, locale),
                            color = orderCostColor(component, palette),
                        )
                    }
                }
            }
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
        Box(Modifier.size(LKSpacing.spacing8.scaledWithFont()).background(color, LKShapes.xs))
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
    Text(name, nameModifier, color = LKTheme.colors.textSecondary, style = LKTheme.typography.footnote)
    BLAmountText(
        text = amount,
        modifier = amountModifier,
        style = LKTheme.typography.footnote.copy(fontWeight = FontWeight.SemiBold),
        color = LKTheme.colors.textPrimary,
    )
}

/**
 * 成本項目的名稱
 *
 * @param component 成本項目
 * @return 固定項目的名稱；費用是使用者輸入的名稱，不翻譯
 */
@Composable
private fun costName(component: OrderDetailCostComponent): String = when (component.kind) {
    OrderDetailCostKind.ITEM_COST -> stringResource(R.string.orders_detail_label_item_cost)

    OrderDetailCostKind.DOMESTIC_SHIPPING -> stringResource(R.string.orders_detail_label_local_shipping)

    OrderDetailCostKind.INTERNATIONAL_SHIPPING -> stringResource(R.string.orders_detail_label_international_shipping)

    OrderDetailCostKind.FOREIGN_DOMESTIC_SHIPPING ->
        stringResource(R.string.orders_detail_label_foreign_local_shipping)

    OrderDetailCostKind.FEE -> component.feeName.orEmpty()
}

/**
 * 成本項目的顏色；固定項目的顏色不變，費用依位置輪流使用三種顏色
 *
 * @param component 成本項目
 * @param palette 目前主題的顏色
 * @return 圖與圖例共用的顏色
 */
internal fun orderCostColor(component: OrderDetailCostComponent, palette: LedgerPalette): Color =
    when (component.kind) {
        OrderDetailCostKind.ITEM_COST -> palette.accent

        OrderDetailCostKind.DOMESTIC_SHIPPING -> palette.indigo

        OrderDetailCostKind.INTERNATIONAL_SHIPPING -> palette.pink

        OrderDetailCostKind.FOREIGN_DOMESTIC_SHIPPING -> palette.yellow

        OrderDetailCostKind.FEE -> {
            val feeColors = listOf(palette.orange, palette.teal, palette.purple)
            feeColors[(component.feeIndex ?: 0) % feeColors.size]
        }
    }

/** 有費用的成本拆解的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun OrderCostBreakdownCardPreview() {
    LKTheme { previewOrderDetail.costBreakdown?.let { OrderCostBreakdownCard(it) } }
}
