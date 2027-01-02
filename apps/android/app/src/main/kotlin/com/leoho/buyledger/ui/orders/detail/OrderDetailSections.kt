package com.leoho.buyledger.ui.orders.detail

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailCardless
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailData
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailFinancials
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailItem
import com.leoho.buyledger.ui.components.BLStatusBadge
import com.leoho.buyledger.ui.designsystem.BLAmountText
import com.leoho.buyledger.ui.designsystem.BLRowDivider
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.AmountSign
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.UNAVAILABLE_TEXT
import com.leoho.buyledger.ui.format.currencyName
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatCurrency
import com.leoho.buyledger.ui.format.formatDate
import com.leoho.buyledger.ui.format.formatDeduction
import com.leoho.buyledger.ui.format.formatPercent
import com.leoho.buyledger.ui.format.formatTwd
import com.leoho.buyledger.ui.format.joinNames
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKCard
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId

/** 毛利率顯示的小數位數 */
private val marginFractionDigits = 1..1

/**
 * 訂單編號、狀態、日期與幣別
 *
 * @param order 訂單的內容
 * @param timeZone 顯示訂單日期的時區
 */
@Composable
internal fun OrderHeader(order: OrderDetailData, timeZone: ZoneId) {
    val locale = currentLocale
    val date = formatDate(order.dateEpochMillis, DateStyle.MONTH_DAY, timeZone, locale)
    val dateAndCurrency = "$date · ${currencyName(order.currencyCode, locale)}"
    Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
        Text(order.displayId, color = LKTheme.colors.textSecondary, style = LKTheme.typography.footnote)
        if (usesStackedLayout()) {
            BLStatusBadge(order.status)
            Text(dateAndCurrency, color = LKTheme.colors.textSecondary, style = LKTheme.typography.footnote)
        } else {
            Row(
                horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                BLStatusBadge(order.status)
                Text(dateAndCurrency, color = LKTheme.colors.textSecondary, style = LKTheme.typography.footnote)
            }
        }
    }
}

/**
 * 訂單來源、商品類別與開團，內容可以選取
 *
 * @param orderSource 訂單來源；沒有時為 `null`
 * @param categories 商品類別
 * @param campaignNames 開團名稱；空清單代表未歸團
 */
@Composable
internal fun OrderSourceCard(
    orderSource: String?,
    categories: List<String>,
    campaignNames: List<String>,
) {
    LKCard(Modifier.fillMaxWidth()) {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
            SourceField(stringResource(R.string.orders_detail_label_order_source), orderSource ?: UNAVAILABLE_TEXT)
            SourceField(
                title = stringResource(R.string.orders_list_label_item_category),
                value = if (categories.isEmpty()) UNAVAILABLE_TEXT else joinNames(categories),
            )
            SourceField(
                title = stringResource(R.string.orders_detail_title_campaigns),
                value = if (campaignNames.isEmpty()) {
                    stringResource(R.string.orders_detail_label_unassigned)
                } else {
                    joinNames(campaignNames)
                },
            )
        }
    }
}

/**
 * 來源卡片的一個欄位，標題與內容朗讀成一個元素
 *
 * @param title 欄位的名稱
 * @param value 欄位的內容，可以選取
 */
@Composable
private fun SourceField(title: String, value: String) {
    Column(
        modifier = Modifier.fillMaxWidth().semantics(mergeDescendants = true) {},
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
    ) {
        CardTitle(title)
        SelectionContainer {
            Text(
                text = value,
                color = LKTheme.colors.textPrimary,
                style = LKTheme.typography.subhead.copy(fontWeight = FontWeight.SemiBold),
            )
        }
    }
}

/**
 * 獲利與毛利率，下面是總收款、總成本與費用；字級放大時都改成上下排列
 *
 * @param financials 獲利與收款摘要
 */
@Composable
internal fun OrderFinancialsCard(financials: OrderDetailFinancials) {
    LKCard(Modifier.fillMaxWidth()) {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16)) {
            if (usesStackedLayout()) {
                Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
                    Profit(financials)
                    Margin(financials.margin, Alignment.Start)
                    BLRowDivider(startIndent = LKSpacing.spacing0)
                    Metrics(financials)
                }
            } else {
                Row(
                    horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
                    verticalAlignment = Alignment.Bottom,
                ) {
                    Profit(financials, Modifier.weight(1f))
                    Margin(financials.margin, Alignment.End)
                }
                BLRowDivider(startIndent = LKSpacing.spacing0)
                Row(horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
                    Metrics(financials, Modifier.weight(1f))
                }
            }
        }
    }
}

/**
 * 有正負號的獲利；顏色之外，正負號也說明是獲利或虧損
 *
 * @param financials 獲利與收款摘要
 * @param modifier 決定寬度的 modifier
 */
@Composable
private fun Profit(financials: OrderDetailFinancials, modifier: Modifier = Modifier) {
    LabeledAmount(
        label = stringResource(R.string.orders_detail_label_profit),
        labelStyle = LKTheme.typography.footnote.copy(fontWeight = FontWeight.SemiBold),
        value = formatTwd(financials.profit, currentLocale, AmountSign.ALWAYS),
        valueStyle = LKTheme.typography.display.copy(fontWeight = FontWeight.Bold),
        valueColor = if (financials.isProfitNegative) LKTheme.colors.dangerInk else LKTheme.colors.successInk,
        modifier = modifier,
    )
}

/**
 * 毛利率
 *
 * @param margin 獲利占收款的比例；沒有收款時為 `null`
 * @param alignment 名稱與數值的水平對齊
 */
@Composable
private fun Margin(margin: String?, alignment: Alignment.Horizontal) {
    LabeledAmount(
        label = stringResource(R.string.orders_detail_label_gross_margin),
        labelStyle = LKTheme.typography.footnote.copy(fontWeight = FontWeight.SemiBold),
        value = formatPercent(margin, marginFractionDigits),
        valueStyle = LKTheme.typography.title3.copy(fontWeight = FontWeight.Bold),
        alignment = alignment,
    )
}

/**
 * 總收款、總成本與費用，由外層決定左右或上下排列
 *
 * @param financials 獲利與收款摘要
 * @param itemModifier 套用在每一項的 modifier
 */
@Composable
private fun Metrics(financials: OrderDetailFinancials, itemModifier: Modifier = Modifier) {
    val locale = currentLocale
    listOf(
        R.string.orders_detail_label_total_payment to financials.revenue,
        R.string.orders_detail_label_total_cost to financials.totalCost,
        R.string.orders_detail_label_fees to financials.fees,
    ).forEach { (labelId, amount) ->
        LabeledAmount(
            label = stringResource(labelId),
            labelStyle = LKTheme.typography.caption,
            value = formatTwd(amount, locale),
            valueStyle = LKTheme.typography.subhead.copy(fontWeight = FontWeight.SemiBold),
            modifier = itemModifier,
        )
    }
}

/**
 * 上面是名稱、下面是數值，朗讀成一個元素
 *
 * @param label 名稱
 * @param labelStyle 名稱的樣式
 * @param value 已經格式化的數值，維持一行
 * @param valueStyle 數值的樣式
 * @param modifier 套用在整組的 modifier
 * @param valueColor 數值的顏色；沒有指定時是主要的文字色
 * @param alignment 名稱與數值的水平對齊
 */
@Composable
private fun LabeledAmount(
    label: String,
    labelStyle: TextStyle,
    value: String,
    valueStyle: TextStyle,
    modifier: Modifier = Modifier,
    valueColor: Color = LKTheme.colors.textPrimary,
    alignment: Alignment.Horizontal = Alignment.Start,
) {
    Column(
        modifier = modifier.semantics(mergeDescendants = true) {},
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
        horizontalAlignment = alignment,
    ) {
        Text(label, color = LKTheme.colors.textSecondary, style = labelStyle)
        BLAmountText(value, style = valueStyle, color = valueColor)
    }
}

/**
 * 無卡的折抵與補款
 *
 * @param cardless 無卡明細
 */
@Composable
internal fun OrderCardlessCard(cardless: OrderDetailCardless) {
    val locale = currentLocale
    LKCard(Modifier.fillMaxWidth()) {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
            CardTitle(stringResource(R.string.orders_detail_label_cardless_details), Modifier.semantics { heading() })
            CardlessRow(
                label = stringResource(R.string.orders_detail_label_cardless_deduction),
                amount = formatDeduction(cardless.deductionAmount, locale),
                amountColor = LKTheme.colors.dangerInk,
            )
            CardlessRow(
                label = stringResource(R.string.orders_detail_label_cardless_topup),
                amount = formatTwd(cardless.supplementAmount, locale, AmountSign.ALWAYS),
                amountColor = LKTheme.colors.successInk,
            )
        }
    }
}

/**
 * 無卡明細的一列，朗讀成一個元素；字級放大時金額移到名稱下方
 *
 * @param label 名稱
 * @param amount 有正負號的金額
 * @param amountColor 金額的顏色
 */
@Composable
private fun CardlessRow(
    label: String,
    amount: String,
    amountColor: Color,
) {
    val labelText = @Composable { modifier: Modifier ->
        Text(label, modifier, color = LKTheme.colors.textPrimary, style = LKTheme.typography.subhead)
    }
    val amountText = @Composable { modifier: Modifier ->
        BLAmountText(
            text = amount,
            modifier = modifier,
            style = LKTheme.typography.subhead.copy(fontWeight = FontWeight.SemiBold),
            color = amountColor,
        )
    }
    val rowModifier = Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}
    if (usesStackedLayout()) {
        Column(rowModifier, verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4)) {
            labelText(Modifier)
            amountText(Modifier)
        }
    } else {
        Row(rowModifier, horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
            labelText(Modifier.weight(1f).alignByBaseline())
            amountText(Modifier.alignByBaseline())
        }
    }
}

/**
 * 商品的名稱、數量與小計
 *
 * @param items 商品，至少一項
 * @param currencyCode 小計的幣別
 */
@Composable
internal fun OrderItemsSection(items: List<OrderDetailItem>, currencyCode: String) {
    Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
        SectionTitle(stringResource(R.string.orders_detail_label_item_details))
        LKCard(Modifier.fillMaxWidth(), flush = true) {
            Column {
                items.forEachIndexed { index, item ->
                    if (index > 0) BLRowDivider(startIndent = LKSpacing.spacing16)
                    ItemRow(item, formatCurrency(item.subtotal, currencyCode, currentLocale))
                }
            }
        }
    }
}

/**
 * 一項商品，朗讀成一個元素；字級放大時小計移到下方
 *
 * @param item 商品
 * @param subtotal 已經格式化的小計
 */
@Composable
private fun ItemRow(item: OrderDetailItem, subtotal: String) {
    val rowModifier = Modifier
        .fillMaxWidth()
        .semantics(mergeDescendants = true) {}
        .padding(LKSpacing.spacing16)
    val subtotalText = @Composable { modifier: Modifier ->
        BLAmountText(
            text = subtotal,
            modifier = modifier,
            style = LKTheme.typography.subhead.copy(fontWeight = FontWeight.SemiBold),
            color = LKTheme.colors.textPrimary,
        )
    }
    if (usesStackedLayout()) {
        Column(rowModifier, verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4)) {
            ItemTexts(item)
            subtotalText(Modifier)
        }
    } else {
        Row(rowModifier, horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
            Column(
                modifier = Modifier.weight(1f).alignByBaseline(),
                verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
            ) {
                ItemTexts(item)
            }
            subtotalText(Modifier.alignByBaseline())
        }
    }
}

/**
 * 商品的名稱與數量，上下排列
 *
 * @param item 商品
 */
@Composable
private fun ItemTexts(item: OrderDetailItem) {
    Text(
        text = item.name,
        color = LKTheme.colors.textPrimary,
        style = LKTheme.typography.subhead.copy(fontWeight = FontWeight.SemiBold),
    )
    Text(
        text = stringResource(R.string.orders_detail_label_quantity, item.quantity),
        color = LKTheme.colors.textSecondary,
        style = LKTheme.typography.caption,
    )
}

/**
 * 備註，文字可以選取
 *
 * @param notes 備註的原文
 */
@Composable
internal fun OrderNotesSection(notes: String) {
    Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
        SectionTitle(stringResource(R.string.orders_detail_label_notes))
        LKCard(Modifier.fillMaxWidth()) {
            SelectionContainer {
                Text(notes, color = LKTheme.colors.textPrimary, style = LKTheme.typography.subhead)
            }
        }
    }
}

/**
 * 卡片上方的區塊標題
 *
 * @param title 區塊的名稱
 */
@Composable
internal fun SectionTitle(title: String) {
    Text(
        text = title,
        modifier = Modifier.semantics { heading() },
        color = LKTheme.colors.textPrimary,
        style = LKTheme.typography.headline,
    )
}

/**
 * 卡片裡的小標題，英文以大寫顯示
 *
 * @param title 標題
 * @param modifier 套用在文字的 modifier
 */
@Composable
private fun CardTitle(title: String, modifier: Modifier = Modifier) {
    Text(
        text = title.uppercase(currentLocale),
        modifier = modifier,
        color = LKTheme.colors.textSecondary,
        style = LKTheme.typography.footnote.copy(fontWeight = FontWeight.SemiBold),
    )
}

/** 虧損而且沒有來源與類別的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun OrderDetailSectionsPreview() {
    LKTheme {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16)) {
            OrderSourceCard(orderSource = null, categories = emptyList(), campaignNames = listOf("四月韓國團"))
            OrderFinancialsCard(
                previewOrderDetail.financials.copy(profit = "-1200", isProfitNegative = true, margin = null),
            )
        }
    }
}
