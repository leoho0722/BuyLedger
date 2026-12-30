package com.leoho.buyledger.ui.campaigns

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailContent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDistributionItem
import com.leoho.buyledger.shared.presentation.campaigns.CampaignOrderItem
import com.leoho.buyledger.shared.presentation.campaigns.CampaignSettlement
import com.leoho.buyledger.ui.designsystem.BLAmountText
import com.leoho.buyledger.ui.designsystem.BLExpandableRow
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLLabeledProgress
import com.leoho.buyledger.ui.designsystem.BLRowDivider
import com.leoho.buyledger.ui.designsystem.BLToggleRow
import com.leoho.buyledger.ui.designsystem.BLValueRow
import com.leoho.buyledger.ui.designsystem.LedgerPalette
import com.leoho.buyledger.ui.designsystem.formRowPadding
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatDate
import com.leoho.buyledger.ui.format.formatNumber
import com.leoho.buyledger.ui.format.formatPercent
import com.leoho.buyledger.ui.format.formatProgress
import com.leoho.buyledger.ui.format.formatTwd
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId

/**
 * 開團資訊：名稱、狀態、日期、提醒與備註；沒有值的日期、提醒與備註不顯示
 *
 * @param content 開團的內容
 * @param timeZone 顯示日期的時區
 */
@Composable
internal fun CampaignInformationSection(content: CampaignDetailContent.Loaded, timeZone: ZoneId) {
    val locale = currentLocale
    BLFormSection(title = stringResource(R.string.campaigns_detail_label_campaign_information)) {
        Text(
            text = content.name,
            modifier = Modifier.formRowPadding(),
            color = LKTheme.colors.textPrimary,
            style = LKTheme.typography.bodyStrong,
        )
        StatusRow(content)
        BLValueRow(
            label = stringResource(R.string.campaigns_detail_label_opening_date),
            value = formatDate(content.openDateEpochMillis, DateStyle.SHORT_DATE, timeZone, locale),
        )
        content.closeDateEpochMillis?.let { closeDate ->
            BLValueRow(
                label = stringResource(R.string.campaigns_detail_label_close_date),
                value = formatDate(closeDate, DateStyle.SHORT_DATE, timeZone, locale),
            )
        }
        content.settledDateEpochMillis?.let { settledDate ->
            BLValueRow(
                label = stringResource(R.string.campaigns_detail_label_closing_date),
                value = formatDate(settledDate, DateStyle.SHORT_DATE, timeZone, locale),
            )
        }
        content.reminderEpochMillis?.let { reminder ->
            BLValueRow(
                label = stringResource(R.string.campaigns_detail_label_order_reminder),
                value = formatDate(reminder, DateStyle.SHORT_DATE_TIME, timeZone, locale),
            )
        }
        if (content.notes.isNotEmpty()) {
            Text(
                text = content.notes,
                modifier = Modifier.formRowPadding(),
                color = LKTheme.colors.textSecondary,
                style = LKTheme.typography.subhead,
            )
        }
    }
}

/**
 * 狀態的一列，朗讀成一個元素
 *
 * @param content 開團的內容
 */
@Composable
private fun StatusRow(content: CampaignDetailContent.Loaded) {
    val modifier = Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}.formRowPadding()
    if (usesStackedLayout()) {
        Column(modifier, verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4)) {
            StatusLabel()
            CampaignStatusBadges(content.status, content.isSettled)
        }
    } else {
        Row(
            modifier = modifier,
            horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            StatusLabel(Modifier.weight(1f))
            CampaignStatusBadges(content.status, content.isSettled)
        }
    }
}

/**
 * 狀態那一列的名稱
 *
 * @param modifier 套用在文字的 modifier
 */
@Composable
private fun StatusLabel(modifier: Modifier = Modifier) {
    Text(
        text = stringResource(R.string.orders_list_label_status),
        modifier = modifier,
        color = LKTheme.colors.textPrimary,
        style = LKTheme.typography.body,
    )
}

/**
 * 結團結算：收款、到貨、成本與毛利；讀不懂的數值顯示「—」
 *
 * @param settlement 全部歸屬訂單的結算
 */
@Composable
internal fun CampaignSettlementSection(settlement: CampaignSettlement) {
    val locale = currentLocale
    val palette = LedgerPalette.current
    BLFormSection(title = stringResource(R.string.campaigns_detail_label_campaign_settlement)) {
        BLValueRow(
            label = stringResource(R.string.campaigns_detail_label_receivable),
            value = formatTwd(settlement.receivables, locale),
        )
        BLValueRow(
            label = stringResource(R.string.orders_edit_label_paid),
            value = formatTwd(settlement.receivedAmount, locale),
        )
        BLValueRow(
            label = stringResource(R.string.campaigns_detail_label_unpaid),
            value = formatTwd(settlement.outstandingAmount, locale),
        )
        BLLabeledProgress(
            label = stringResource(R.string.campaigns_detail_label_payment_progress),
            value = formatPercent(settlement.receivedRatio, fractionDigits = 0..0),
            progress = settlement.receivedRatio.toFloat(),
            tint = palette.green,
            modifier = Modifier.formRowPadding(),
        )
        BLLabeledProgress(
            label = stringResource(R.string.campaigns_detail_label_arrival_progress),
            value = formatProgress(settlement.arrivedCount, settlement.expectedArrivalCount),
            progress = settlement.arrivalRatio.toFloat(),
            tint = palette.accent,
            modifier = Modifier.formRowPadding(),
        )
        BLValueRow(
            label = stringResource(R.string.orders_detail_label_total_cost),
            value = formatTwd(settlement.totalCost, locale),
        )
        BLValueRow(
            label = stringResource(R.string.orders_detail_label_gross_profit),
            value = formatTwd(settlement.profit, locale),
        )
        BLValueRow(
            label = stringResource(R.string.campaigns_detail_label_profit_margin),
            value = formatPercent(settlement.margin, fractionDigits = 1..1),
        )
    }
}

/**
 * 客戶分貨：可以只看未收款，展開客戶後逐筆切換收款狀態
 *
 * @param customers 要顯示的客戶，已經套用未收款的篩選
 * @param isShowingUnpaidOnly 是否只看未收款
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun CampaignDistributionSection(
    customers: List<CampaignDistributionItem>,
    isShowingUnpaidOnly: Boolean,
    onIntent: (CampaignDetailIntent) -> Unit,
) {
    BLFormSection(title = stringResource(R.string.campaigns_detail_label_customer_allocation)) {
        BLToggleRow(
            label = stringResource(R.string.campaigns_detail_label_unpaid_only),
            isOn = isShowingUnpaidOnly,
            onChange = { onIntent(CampaignDetailIntent.UnpaidOnlyToggled(it)) },
        )
        if (customers.isEmpty()) {
            Text(
                text = stringResource(
                    if (isShowingUnpaidOnly) {
                        R.string.campaigns_detail_message_all_orders_paid
                    } else {
                        R.string.campaigns_detail_message_no_assigned_orders
                    },
                ),
                modifier = Modifier.formRowPadding(),
                color = LKTheme.colors.textSecondary,
                style = LKTheme.typography.subhead,
            )
        }
        customers.forEach { customer ->
            key(customer.customerName) {
                CustomerRow(customer, onReceiptToggle = { onIntent(CampaignDetailIntent.ReceiptToggleTapped(it)) })
            }
        }
    }
}

/**
 * 一位客戶，預設收合
 *
 * @param customer 要顯示的客戶
 * @param onReceiptToggle 使用者切換一筆訂單的收款狀態，參數是訂單編號
 */
@Composable
private fun CustomerRow(customer: CampaignDistributionItem, onReceiptToggle: (String) -> Unit) {
    var isExpanded by rememberSaveable { mutableStateOf(false) }
    BLExpandableRow(
        isExpanded = isExpanded,
        onToggle = { isExpanded = !isExpanded },
        header = { CustomerSummary(customer) },
        content = {
            customer.orders.forEach { order ->
                BLRowDivider(startIndent = LKSpacing.spacing24)
                OrderRow(order, onReceiptToggle = { onReceiptToggle(order.orderId) })
            }
        },
    )
}

/**
 * 客戶的收款狀態、名稱、件數與金額；大字級時件數與金額移到名稱下方
 *
 * @receiver 可以展開的列的標題
 * @param customer 要顯示的客戶
 */
@Composable
private fun RowScope.CustomerSummary(customer: CampaignDistributionItem) {
    val colors = LKTheme.colors
    Icon(
        imageVector = if (customer.isFullyReceived) BLIcons.CheckCircleFilled else BLIcons.CircleOutline,
        contentDescription = stringResource(
            if (customer.isFullyReceived) {
                R.string.orders_general_status_received
            } else {
                R.string.orders_filter_status_pending_payment
            },
        ),
        modifier = Modifier.size(LKSize.iconMd),
        tint = if (customer.isFullyReceived) LedgerPalette.current.green else colors.textSecondary,
    )
    val totals = pluralStringResource(
        R.plurals.campaigns_detail_label_quantity_with_amount,
        customer.totalQuantity.coerceAtMost(Int.MAX_VALUE.toLong()).toInt(),
        formatNumber(customer.totalQuantity.toString()),
        formatTwd(customer.totalAmount, currentLocale),
    )
    if (usesStackedLayout()) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4)) {
            Text(customer.customerName, color = colors.textPrimary, style = LKTheme.typography.label)
            BLAmountText(totals, style = LKTheme.typography.caption, color = colors.textSecondary)
        }
    } else {
        Text(
            text = customer.customerName,
            modifier = Modifier.weight(1f),
            color = colors.textPrimary,
            style = LKTheme.typography.label,
        )
        BLAmountText(totals, style = LKTheme.typography.caption, color = colors.textSecondary)
    }
}

/**
 * 客戶的一筆訂單；大字級時收款狀態移到金額下方
 *
 * @param order 要顯示的訂單
 * @param onReceiptToggle 使用者切換收款狀態
 */
@Composable
private fun OrderRow(order: CampaignOrderItem, onReceiptToggle: () -> Unit) {
    val colors = LKTheme.colors
    val typography = LKTheme.typography
    val amount = formatTwd(order.chargedAmount, currentLocale)
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(start = LKSpacing.spacing24, end = LKSpacing.spacing16, top = LKSpacing.spacing12),
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
    ) {
        Column(
            modifier = Modifier.semantics(mergeDescendants = true) {},
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
        ) {
            Text(order.displayId, color = colors.textSecondary, style = typography.caption)
            Text(
                text = order.itemSummary ?: stringResource(R.string.orders_general_label_unnamed_item),
                color = colors.textPrimary,
                style = typography.footnote,
            )
        }
        if (usesStackedLayout()) {
            BLAmountText(amount, style = typography.labelSm, color = colors.textPrimary)
            ReceiptButton(order.receiptStatus, onReceiptToggle)
        } else {
            Row(verticalAlignment = Alignment.CenterVertically) {
                BLAmountText(amount, Modifier.weight(1f), style = typography.labelSm, color = colors.textPrimary)
                ReceiptButton(order.receiptStatus, onReceiptToggle)
            }
        }
    }
}

/**
 * 顯示收款狀態並可以切換的按鈕；點選後等寫入完成才改變
 *
 * @param status 目前的收款狀態
 * @param onClick 使用者切換收款狀態
 */
@Composable
private fun ReceiptButton(status: PaymentReceiptStatus, onClick: () -> Unit) {
    val isReceived = status == PaymentReceiptStatus.RECEIVED
    val color = if (isReceived) LKTheme.colors.successInk else LKTheme.colors.brandInk
    Row(
        modifier = Modifier
            .clip(LKShapes.md)
            .clickable(role = Role.Button, onClick = onClick)
            .defaultMinSize(minWidth = LKSize.tapMinAndroid, minHeight = LKSize.tapMinAndroid)
            .padding(horizontal = LKSpacing.spacing8),
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(
            imageVector = if (isReceived) BLIcons.CheckCircleFilled else BLIcons.CircleOutline,
            contentDescription = null,
            modifier = Modifier.size(LKSize.iconMd),
            tint = color,
        )
        Text(
            text = stringResource(
                if (isReceived) {
                    R.string.orders_general_status_received
                } else {
                    R.string.orders_filter_status_pending_payment
                },
            ),
            color = color,
            style = LKTheme.typography.caption,
        )
    }
}

/** 展開的訂單的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun OrderRowPreview() {
    LKTheme {
        Column(Modifier.background(LKTheme.colors.bgSurface)) {
            previewFigures.distribution.flatMap { it.orders }.forEach { order ->
                OrderRow(order, onReceiptToggle = {})
                OrderRow(
                    order = order.copy(itemSummary = null, receiptStatus = PaymentReceiptStatus.RECEIVED),
                    onReceiptToggle = {},
                )
            }
        }
    }
}
