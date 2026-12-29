package com.leoho.buyledger.ui.quote

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.presentation.quote.QuoteContent
import com.leoho.buyledger.shared.presentation.quote.QuoteFee
import com.leoho.buyledger.shared.presentation.quote.QuoteIntent
import com.leoho.buyledger.ui.designsystem.BLIconButton
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLNumberRow
import com.leoho.buyledger.ui.designsystem.BLPlainButton
import com.leoho.buyledger.ui.designsystem.BLSelectionRow
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKCard
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 訂單來源、付款方式與每一筆費用
 *
 * @param content 目前的選擇與費用
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun QuoteFeesCard(content: QuoteContent, onIntent: (QuoteIntent) -> Unit) {
    val pleaseSelect = stringResource(R.string.quote_calculator_label_please_select)
    LKCard(Modifier.fillMaxWidth(), flush = true) {
        QuoteCardTitle(stringResource(R.string.quote_calculator_label_fees))
        BLSelectionRow(
            label = stringResource(R.string.orders_detail_label_order_source),
            value = content.orderSource.ifEmpty { null },
            placeholder = pleaseSelect,
            onClick = { onIntent(QuoteIntent.OrderSourcePickerTapped) },
        )
        BLSelectionRow(
            label = stringResource(R.string.orders_list_label_payment_method),
            value = content.paymentMethod.ifEmpty { null },
            placeholder = if (content.isPaymentMethodSelectable) {
                pleaseSelect
            } else {
                stringResource(R.string.quote_calculator_label_select_order_source_first)
            },
            onClick = { onIntent(QuoteIntent.PaymentMethodPickerTapped) },
            enabled = content.isPaymentMethodSelectable,
        )
        content.fees.forEach { fee ->
            key(fee.name) {
                FeeRow(
                    fee = fee,
                    onValueChange = { onIntent(QuoteIntent.FeeValueChanged(fee.name, it)) },
                    onDelete = { onIntent(QuoteIntent.FeeDeleted(fee.name)) },
                )
            }
        }
        BLPlainButton(
            label = stringResource(R.string.orders_lookup_label_add_fee),
            onClick = { onIntent(QuoteIntent.FeeItemPickerTapped) },
            modifier = Modifier.padding(start = LKSpacing.spacing4, bottom = LKSpacing.spacing8),
            icon = LKIcons.Plus,
        )
    }
}

/**
 * 一筆費用的數值與刪除鍵；字級放大時刪除鍵排到數值下方
 *
 * @param fee 費用
 * @param onValueChange 使用者輸入時呼叫
 * @param onDelete 使用者要刪除這筆費用
 */
@Composable
private fun FeeRow(
    fee: QuoteFee,
    onValueChange: (String) -> Unit,
    onDelete: () -> Unit,
) {
    val focusManager = LocalFocusManager.current
    var hasFocus by remember { mutableStateOf(false) }

    /** 費用的數值 */
    @Composable
    fun Value(modifier: Modifier) {
        BLNumberRow(
            label = fee.name,
            value = fee.value,
            onValueChange = onValueChange,
            modifier = modifier,
            fractionDigits = when (fee.calculation) {
                FeeCalculation.RATE -> 2..2
                FeeCalculation.FIXED_AMOUNT -> 0..2
            },
            unit = when (fee.calculation) {
                FeeCalculation.RATE -> "%"
                FeeCalculation.FIXED_AMOUNT -> "TWD"
            },
        )
    }

    /** 刪除這筆費用 */
    @Composable
    fun DeleteButton() {
        BLIconButton(
            icon = BLIcons.MinusCircle,
            label = stringResource(R.string.common_action_button_delete),
            onClick = {
                // 正在輸入的欄位要消失，先收起鍵盤
                if (hasFocus) focusManager.clearFocus()
                onDelete()
            },
            modifier = Modifier.semantics { stateDescription = fee.name },
            tint = LKTheme.colors.danger,
        )
    }

    val rowModifier = Modifier.fillMaxWidth().onFocusChanged { hasFocus = it.hasFocus }
    if (usesStackedLayout()) {
        Column(rowModifier, horizontalAlignment = Alignment.End) {
            Value(Modifier)
            DeleteButton()
        }
    } else {
        Row(rowModifier, verticalAlignment = Alignment.CenterVertically) {
            Value(Modifier.weight(1f))
            DeleteButton()
        }
    }
}
