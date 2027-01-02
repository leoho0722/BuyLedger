package com.leoho.buyledger.ui.fx

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.fx.FXContent
import com.leoho.buyledger.ui.designsystem.BLAmountText
import com.leoho.buyledger.ui.designsystem.BLNumberField
import com.leoho.buyledger.ui.designsystem.BLSelectionRow
import com.leoho.buyledger.ui.format.currencyName
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatRate
import com.leoho.buyledger.ui.format.formatTwd
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKCard
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 來源幣別、金額與換算成新台幣的結果
 *
 * @param content 要顯示的內容
 * @param onAmountChange 使用者輸入金額時呼叫
 * @param onCurrencyClick 使用者要選擇來源幣別
 */
@Composable
internal fun FXConverterCard(
    content: FXContent,
    onAmountChange: (String) -> Unit,
    onCurrencyClick: () -> Unit,
) {
    val enterAmount = stringResource(R.string.fx_rates_action_enter_amount)
    LKCard(Modifier.fillMaxWidth()) {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
            FieldTitle(stringResource(R.string.orders_list_label_from))
            BLSelectionRow(
                label = stringResource(R.string.fx_rates_label_source_currency),
                value = currencyName(content.fromCurrencyCode, currentLocale),
                placeholder = stringResource(R.string.quote_calculator_label_please_select),
                onClick = onCurrencyClick,
                modifier = Modifier.clip(LKShapes.md).background(LKTheme.colors.bgSubtle),
            )
            FieldTitle(stringResource(R.string.orders_detail_label_amount), Modifier.padding(top = LKSpacing.spacing8))
            BLNumberField(
                value = content.amount,
                onValueChange = onAmountChange,
                label = enterAmount,
                modifier = Modifier.fillMaxWidth(),
                fractionDigits = 0..2,
                textStyle = LKTheme.typography.display.copy(fontWeight = FontWeight.Bold),
                textAlign = TextAlign.Start,
                placeholder = enterAmount,
            )
            HorizontalDivider(
                modifier = Modifier.padding(vertical = LKSpacing.spacing8),
                thickness = LKSize.hairline,
                color = LKTheme.colors.borderSubtle,
            )
            ConversionResult(content)
        }
    }
}

/**
 * 欄位上方的標題，英文顯示成大寫
 *
 * @param title 標題
 * @param modifier 套用在標題的 modifier
 */
@Composable
private fun FieldTitle(title: String, modifier: Modifier = Modifier) {
    Text(
        text = title.uppercase(currentLocale),
        modifier = modifier,
        color = LKTheme.colors.textSecondary,
        style = LKTheme.typography.labelSm,
    )
}

/**
 * 換算成新台幣的金額與使用的匯率，朗讀成一個元素；沒有匯率時顯示「—」
 *
 * @param content 換算的結果與匯率
 */
@Composable
private fun ConversionResult(content: FXContent) {
    val ink = LKTheme.colors.brandInk
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(LKTheme.colors.brandSubtle, LKShapes.md)
            .padding(LKSpacing.spacing12)
            .semantics(mergeDescendants = true) {},
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
    ) {
        Text(stringResource(R.string.fx_rates_label_twd), color = ink, style = LKTheme.typography.labelSm)
        BLAmountText(
            text = formatTwd(content.convertedTwd, currentLocale),
            style = LKTheme.typography.display.copy(fontWeight = FontWeight.Bold),
            color = ink,
        )
        // 有匯率卻沒有結果，代表金額超過能表示的位數
        if (content.rate != null && content.convertedTwd == null) {
            Text(
                text = stringResource(R.string.quote_calculator_message_amount_out_of_range),
                color = ink,
                style = LKTheme.typography.caption,
            )
        }
        Text(
            text = stringResource(
                R.string.fx_rates_label_conversion_rate,
                content.fromCurrencyCode,
                formatRate(content.rate),
            ),
            color = ink,
            style = LKTheme.typography.caption,
        )
    }
}
