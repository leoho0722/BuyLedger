package com.leoho.buyledger.ui.fx

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.fx.FXContent
import com.leoho.buyledger.shared.presentation.fx.FXListedRate
import com.leoho.buyledger.ui.designsystem.BLRowDivider
import com.leoho.buyledger.ui.designsystem.formRowPadding
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatDate
import com.leoho.buyledger.ui.format.formatRate
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKCard
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId

/**
 * 各幣別換成新台幣的匯率
 *
 * @param content 各幣別的匯率，以及匯率的來源與時間
 * @param timeZone 顯示匯率時間的時區
 */
@Composable
internal fun FXRatesList(content: FXContent, timeZone: ZoneId) {
    val source = rateSourceText(content, timeZone)
    LKCard(Modifier.fillMaxWidth(), flush = true) {
        Text(
            text = stringResource(R.string.fx_rates_label_live_rates_to),
            modifier = Modifier
                .padding(horizontal = LKSpacing.spacing16)
                .padding(top = LKSpacing.spacing16, bottom = LKSpacing.spacing8)
                .semantics { heading() },
            color = LKTheme.colors.textPrimary,
            style = LKTheme.typography.label,
        )
        content.listedRates.forEachIndexed { index, rate ->
            if (index > 0) BLRowDivider(startIndent = LKSpacing.spacing16)
            RateRow(rate, source)
        }
    }
}

/**
 * 說明匯率的來源與時間
 *
 * @param content 匯率的來源與時間
 * @param timeZone 顯示匯率時間的時區
 * @return 沒有來源時只有時間；還沒讀到匯率時是尚未連線
 */
@Composable
private fun rateSourceText(content: FXContent, timeZone: ZoneId): String {
    val epochMillis = content.rateEpochMillis ?: return stringResource(R.string.fx_rates_label_not_connected)
    val time = formatDate(epochMillis, DateStyle.RATE_TIME, timeZone, currentLocale)
    val source = content.rateSource ?: return time
    return stringResource(R.string.fx_rates_label_source_timestamp, source, time)
}

/**
 * 一個幣別的匯率，朗讀成一個元素；字級放大時匯率排到幣別下方
 *
 * @param rate 幣別與匯率
 * @param source 匯率的來源與時間
 */
@Composable
private fun RateRow(rate: FXListedRate, source: String) {
    val rowModifier = Modifier.fillMaxWidth().formRowPadding().semantics(mergeDescendants = true) {}
    if (usesStackedLayout()) {
        Column(rowModifier, verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4)) {
            CurrencyAndSource(rate.currencyCode, source)
            RateText(rate.rate)
        }
    } else {
        Row(
            modifier = rowModifier,
            horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            CurrencyAndSource(rate.currencyCode, source, Modifier.weight(1f))
            RateText(rate.rate)
        }
    }
}

/**
 * 一單位的幣別，下方是匯率的來源與時間
 *
 * @param currencyCode 幣別代碼
 * @param source 匯率的來源與時間
 * @param modifier 套用在兩行文字外層的 modifier
 */
@Composable
private fun CurrencyAndSource(
    currencyCode: String,
    source: String,
    modifier: Modifier = Modifier,
) {
    Column(modifier) {
        Text("1 $currencyCode", color = LKTheme.colors.textPrimary, style = LKTheme.typography.label)
        Text(source, color = LKTheme.colors.textSecondary, style = LKTheme.typography.caption)
    }
}

/**
 * 換成新台幣的匯率
 *
 * @param rate 匯率；沒有這個幣別的匯率時為 `null`，顯示「—」
 */
@Composable
private fun RateText(rate: String?) {
    Text(
        text = formatRate(rate),
        color = LKTheme.colors.textPrimary,
        style = LKTheme.typography.title3.copy(fontWeight = FontWeight.SemiBold),
    )
}
