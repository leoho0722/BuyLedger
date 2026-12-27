package com.leoho.buyledger.ui.quote

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.quote.QuoteCostKind
import com.leoho.buyledger.shared.presentation.quote.QuoteEstimate
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLLabeledProgress
import com.leoho.buyledger.ui.designsystem.LedgerPalette
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatTwd
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKCard
import io.github.leoho0722.leokit.components.LKEmptyState
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 每一項成本與占總成本的比例；算不出來時說明原因
 *
 * @param estimate 報價的結果
 */
@Composable
internal fun QuoteBreakdownCard(estimate: QuoteEstimate) {
    LKCard(Modifier.fillMaxWidth()) {
        when (estimate) {
            QuoteEstimate.RateUnavailable -> UnavailableBreakdown(
                title = stringResource(R.string.quote_calculator_label_exchange_rate_available),
                message = stringResource(R.string.quote_calculator_message_network_connection_needed),
                icon = BLIcons.CurrencyExchange,
            )
            QuoteEstimate.ShareUnavailable -> UnavailableBreakdown(
                title = stringResource(R.string.quote_calculator_label_breakdown_unavailable),
                message = shareLimitMessage(),
                icon = BLIcons.Percent,
            )
            QuoteEstimate.OutOfRange -> UnavailableBreakdown(
                title = stringResource(R.string.quote_calculator_label_breakdown_unavailable),
                message = stringResource(R.string.quote_calculator_message_amount_out_of_range),
                icon = BLIcons.Percent,
            )
            is QuoteEstimate.Available -> CostLines(estimate)
        }
    }
}

/**
 * 沒有成本明細時的說明
 *
 * @param title 目前沒有什麼
 * @param message 原因
 * @param icon 圖示，只是裝飾
 */
@Composable
private fun UnavailableBreakdown(title: String, message: String, icon: ImageVector) {
    LKEmptyState(title = title, message = message, icon = icon, compact = true)
}

/**
 * 每一項成本與總成本
 *
 * @param estimate 算出來的報價
 */
@Composable
private fun CostLines(estimate: QuoteEstimate.Available) {
    val locale = currentLocale
    val palette = LedgerPalette.current
    val feeKinds = estimate.costLines.map { it.kind }.filterIsInstance<QuoteCostKind.Fee>()
    Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
        Text(
            text = stringResource(R.string.orders_detail_label_cost_breakdown).uppercase(locale),
            modifier = Modifier.semantics { heading() },
            color = LKTheme.colors.textSecondary,
            style = LKTheme.typography.labelSm,
        )
        estimate.costLines.forEach { line ->
            BLLabeledProgress(
                label = costName(line.kind),
                value = formatTwd(line.amountTwd, locale),
                progress = line.share.toFloat(),
                tint = costColor(line.kind, feeKinds, palette),
            )
        }
        HorizontalDivider(thickness = LKSize.hairline, color = LKTheme.colors.borderSubtle)
        TotalCost(formatTwd(estimate.totalCostTwd, locale))
    }
}

/**
 * 總成本，朗讀成一個元素；字級放大時金額排到名稱下方
 *
 * @param amount 已經格式化的金額
 */
@Composable
private fun TotalCost(amount: String) {
    val containerModifier = Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}

    /** 名稱 */
    @Composable
    fun Label(modifier: Modifier = Modifier) {
        Text(
            text = stringResource(R.string.orders_detail_label_total_cost),
            modifier = modifier,
            color = LKTheme.colors.textPrimary,
            style = LKTheme.typography.label,
        )
    }

    /** 金額 */
    @Composable
    fun Amount(modifier: Modifier = Modifier) {
        Text(
            text = amount,
            modifier = modifier,
            color = LKTheme.colors.textPrimary,
            style = LKTheme.typography.label.copy(fontWeight = FontWeight.Bold),
        )
    }

    if (usesStackedLayout()) {
        Column(containerModifier) {
            Label()
            Amount()
        }
    } else {
        Row(containerModifier, horizontalArrangement = Arrangement.SpaceBetween) {
            Label(Modifier.alignByBaseline())
            Amount(Modifier.alignByBaseline())
        }
    }
}

/**
 * 一項成本的名稱
 *
 * @param kind 成本的種類
 * @return 費用是使用者輸入的名稱，其他是固定的名稱
 */
@Composable
private fun costName(kind: QuoteCostKind): String = when (kind) {
    QuoteCostKind.ItemCost -> stringResource(R.string.orders_detail_label_item_cost)
    QuoteCostKind.DomesticShipping -> stringResource(R.string.quote_calculator_label_domestic_shipping)
    QuoteCostKind.InternationalShipping -> stringResource(R.string.orders_detail_label_international_shipping)
    QuoteCostKind.ForeignDomesticShipping -> stringResource(R.string.quote_calculator_label_local_shipping)
    is QuoteCostKind.Fee -> kind.name
}

/**
 * 一項成本的長條顏色；費用依序輪流使用三種顏色
 *
 * @param kind 成本的種類
 * @param feeKinds 明細裡依序的全部費用
 * @param palette 目前主題的顏色
 * @return 長條的顏色
 */
internal fun costColor(kind: QuoteCostKind, feeKinds: List<QuoteCostKind.Fee>, palette: LedgerPalette): Color =
    when (kind) {
        QuoteCostKind.ItemCost -> palette.accent
        QuoteCostKind.DomesticShipping -> palette.indigo
        QuoteCostKind.InternationalShipping -> palette.purple
        QuoteCostKind.ForeignDomesticShipping -> palette.teal
        is QuoteCostKind.Fee -> {
            val feeColors = listOf(palette.orange, palette.pink, palette.yellow)
            feeColors[feeKinds.indexOf(kind).mod(feeColors.size)]
        }
    }
