package com.leoho.buyledger.ui.fx

import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.presentation.fx.FxContent
import com.leoho.buyledger.ui.designsystem.BLStatusStrip
import com.leoho.buyledger.ui.designsystem.BLStatusStripKind
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatDate
import java.time.ZoneId

/**
 * 匯率正在讀取、讀取失敗，或匯率的來源與時間；還沒讀取過時不顯示
 *
 * @param content 讀取的狀態，以及匯率的來源與時間
 * @param timeZone 顯示匯率時間的時區
 * @param onRetry 使用者要重新讀取
 */
@Composable
internal fun FxStatusBanner(
    content: FxContent,
    timeZone: ZoneId,
    onRetry: () -> Unit,
) {
    val failure = content.loadFailure
    when {
        content.isLoading -> BLStatusStrip(
            kind = BLStatusStripKind.LOADING,
            message = stringResource(R.string.fx_rates_label_updating_exchange_rates),
        )

        failure != null -> BLStatusStrip(BLStatusStripKind.WARNING, failureMessage(failure), onRetry = onRetry)

        content.rateEpochMillis != null -> BLStatusStrip(
            kind = BLStatusStripKind.SUCCESS,
            message = loadedMessage(
                source = content.rateSource,
                time = formatDate(content.rateEpochMillis, DateStyle.RATE_TIME, timeZone, currentLocale),
            ),
        )
    }
}

/**
 * 說明讀到的匯率從哪裡來
 *
 * @param source 來源名稱；後端沒有提供時為 `null`
 * @param time 匯率的時間
 * @return 顯示給使用者的說明，沒有來源時只有時間
 */
@Composable
private fun loadedMessage(source: String?, time: String): String = if (source == null) {
    stringResource(R.string.fx_rates_message_updated_timestamp, time)
} else {
    stringResource(R.string.fx_rates_message_source_timestamp, source, time)
}

/**
 * 說明為什麼沒有讀到匯率
 *
 * @param failure 失敗的類別
 * @return 顯示給使用者的說明
 */
@Composable
private fun failureMessage(failure: NetworkFailure): String = when (failure) {
    NetworkFailure.Transport -> stringResource(R.string.fx_rates_message_network_error_occurred)

    is NetworkFailure.Http -> stringResource(R.string.fx_rates_message_http_error_code, failure.statusCode)

    NetworkFailure.Decoding -> stringResource(R.string.fx_rates_message_exchangerate_data_invalid)

    NetworkFailure.AppVerificationFailed -> stringResource(R.string.fx_rates_message_app_verification_failed)

    // 前四種只有 AI 供應商會回報，匯率不會產生
    NetworkFailure.InvalidKey,
    NetworkFailure.PermissionDenied,
    NetworkFailure.QuotaExceeded,
    is NetworkFailure.Api,
    NetworkFailure.Unclassified,
    -> stringResource(R.string.fx_rates_message_rates_unavailable)
}
