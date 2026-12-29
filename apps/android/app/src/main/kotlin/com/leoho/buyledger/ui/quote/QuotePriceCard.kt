package com.leoho.buyledger.ui.quote

import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.quote.QuoteEstimate
import com.leoho.buyledger.ui.designsystem.BLAmountText
import com.leoho.buyledger.ui.designsystem.BLHeroCard
import com.leoho.buyledger.ui.designsystem.LedgerPalette
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatPercent
import com.leoho.buyledger.ui.format.formatPercentPoints
import com.leoho.buyledger.ui.format.formatTwd
import io.github.leoho0722.leokit.LKTheme

/**
 * 建議售價，下方是預估獲利或算不出來的原因；朗讀成一個元素
 *
 * @param estimate 報價的結果
 */
@Composable
internal fun QuotePriceCard(estimate: QuoteEstimate) {
    val price = (estimate as? QuoteEstimate.Available)?.suggestedTwd
    val message = priceMessage(estimate)
    BLHeroCard(Modifier.semantics(mergeDescendants = true) {}) {
        Text(
            text = stringResource(R.string.quote_calculator_label_suggested_price).uppercase(currentLocale),
            style = LKTheme.typography.labelSm,
        )
        BLAmountText(
            text = formatTwd(price, currentLocale),
            style = LKTheme.typography.display.copy(fontWeight = FontWeight.Bold),
            color = LedgerPalette.current.onHero,
        )
        if (message != null) Text(message, style = LKTheme.typography.footnote)
    }
}

/**
 * 建議售價下方的一行
 *
 * @param estimate 報價的結果
 * @return 預估獲利或算不出來的原因；售價是 0、沒有獲利可以顯示時為 `null`
 */
@Composable
private fun priceMessage(estimate: QuoteEstimate): String? = when (estimate) {
    QuoteEstimate.RateUnavailable -> stringResource(R.string.quote_calculator_message_exchange_rate_available)

    QuoteEstimate.ShareUnavailable -> shareLimitMessage()

    QuoteEstimate.OutOfRange -> stringResource(R.string.quote_calculator_message_amount_out_of_range)

    is QuoteEstimate.Available -> estimate.profit?.let { profit ->
        stringResource(
            R.string.quote_calculator_label_estimated_profit,
            formatTwd(profit.amountTwd, currentLocale),
            formatPercentPoints(profit.marginPercent, fractionDigits = 1..1),
        )
    }
}

/**
 * 說明目標毛利加上抽成的上限
 *
 * @return 例如「目標毛利加上抽成比例必須低於 100% 才能計算建議售價。」
 */
@Composable
internal fun shareLimitMessage(): String = stringResource(
    R.string.quote_calculator_message_available_share_limit_notice,
    formatPercent("1", fractionDigits = 0..1),
)
