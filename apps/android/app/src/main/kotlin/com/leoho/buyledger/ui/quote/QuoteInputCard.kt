package com.leoho.buyledger.ui.quote

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.quote.QuoteAmountField
import com.leoho.buyledger.shared.presentation.quote.QuoteAmounts
import com.leoho.buyledger.shared.presentation.quote.QuoteIntent
import com.leoho.buyledger.ui.designsystem.BLNumberRow
import com.leoho.buyledger.ui.designsystem.BLSelectionRow
import com.leoho.buyledger.ui.format.currencyName
import com.leoho.buyledger.ui.format.currentLocale
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKCard
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 來源幣別、商品金額、三種運費與目標毛利
 *
 * @param currencyCode 來源幣別代碼
 * @param amounts 五個數值
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun QuoteInputCard(
    currencyCode: String,
    amounts: QuoteAmounts,
    onIntent: (QuoteIntent) -> Unit,
) {
    val twdPerItem = stringResource(R.string.quote_calculator_label_twd_item)
    LKCard(Modifier.fillMaxWidth(), flush = true) {
        QuoteCardTitle(stringResource(R.string.quote_calculator_label_item_information))
        BLSelectionRow(
            label = stringResource(R.string.fx_rates_label_source_currency),
            value = currencyName(currencyCode, currentLocale),
            placeholder = stringResource(R.string.quote_calculator_label_please_select),
            onClick = { onIntent(QuoteIntent.CurrencyPickerTapped) },
            // 正體中文只顯示名稱，下面的欄位以代碼當單位
            modifier = Modifier.semantics { stateDescription = currencyCode },
        )
        BLNumberRow(
            label = stringResource(R.string.quote_calculator_label_item_price),
            value = amounts.itemPrice,
            onValueChange = { onIntent(QuoteIntent.AmountChanged(QuoteAmountField.ITEM_PRICE, it)) },
            fractionDigits = 0..2,
            unit = currencyCode,
        )
        BLNumberRow(
            label = stringResource(R.string.quote_calculator_label_local_shipping),
            value = amounts.foreignDomesticShipping,
            onValueChange = { onIntent(QuoteIntent.AmountChanged(QuoteAmountField.FOREIGN_DOMESTIC_SHIPPING, it)) },
            fractionDigits = 0..2,
            unit = currencyCode,
        )
        BLNumberRow(
            label = stringResource(R.string.quote_calculator_label_domestic_shipping),
            value = amounts.domesticShippingTwd,
            onValueChange = { onIntent(QuoteIntent.AmountChanged(QuoteAmountField.DOMESTIC_SHIPPING_TWD, it)) },
            unit = twdPerItem,
        )
        BLNumberRow(
            label = stringResource(R.string.orders_detail_label_international_shipping),
            value = amounts.internationalShippingTwd,
            onValueChange = { onIntent(QuoteIntent.AmountChanged(QuoteAmountField.INTERNATIONAL_SHIPPING_TWD, it)) },
            unit = twdPerItem,
        )
        BLNumberRow(
            label = stringResource(R.string.quote_calculator_label_target_margin),
            value = amounts.targetMarginPercent,
            onValueChange = { onIntent(QuoteIntent.AmountChanged(QuoteAmountField.TARGET_MARGIN_PERCENT, it)) },
            modifier = Modifier.padding(bottom = LKSpacing.spacing8),
            unit = "%",
        )
    }
}

/**
 * 卡片裡最上方的標題，和下面每一列的文字對齊；英文顯示成大寫
 *
 * @param title 標題
 */
@Composable
internal fun QuoteCardTitle(title: String) {
    Text(
        text = title.uppercase(currentLocale),
        modifier = Modifier
            .padding(horizontal = LKSpacing.spacing16)
            .padding(top = LKSpacing.spacing16, bottom = LKSpacing.spacing4)
            .semantics { heading() },
        color = LKTheme.colors.textSecondary,
        style = LKTheme.typography.labelSm,
    )
}
