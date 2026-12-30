package com.leoho.buyledger.ui.quote

import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.presentation.quote.QuoteEstimate
import com.leoho.buyledger.shared.presentation.quote.QuoteRateStatus
import com.leoho.buyledger.ui.designsystem.BLStatusStrip
import com.leoho.buyledger.ui.designsystem.BLStatusStripKind

/**
 * 匯率正在讀取、不能使用，或目標毛利太高；都不成立時不顯示
 *
 * @param rateStatus 匯率能不能使用
 * @param estimate 報價的結果
 * @param onRetry 使用者要重新讀取匯率
 */
@Composable
internal fun QuoteStatusBanner(
    rateStatus: QuoteRateStatus,
    estimate: QuoteEstimate,
    onRetry: () -> Unit,
) {
    when (rateStatus) {
        QuoteRateStatus.Loading -> BLStatusStrip(
            kind = BLStatusStripKind.LOADING,
            message = stringResource(R.string.quote_calculator_label_loading_exchange_rates),
        )

        is QuoteRateStatus.Unavailable -> BLStatusStrip(
            kind = BLStatusStripKind.WARNING,
            message = unavailableRateMessage(rateStatus.failure),
            onRetry = onRetry,
        )

        QuoteRateStatus.Usable -> if (estimate == QuoteEstimate.ShareUnavailable) {
            BLStatusStrip(BLStatusStripKind.INFO, shareLimitMessage())
        }
    }
}

/**
 * 說明為什麼沒有匯率可以使用
 *
 * @param failure 讀取失敗的類別；讀到的匯率裡沒有這個幣別時為 `null`
 * @return 顯示給使用者的說明
 */
@Composable
private fun unavailableRateMessage(failure: NetworkFailure?): String = when (failure) {
    NetworkFailure.Transport -> stringResource(R.string.quote_calculator_message_network_error_occurred)

    is NetworkFailure.Http -> stringResource(R.string.quote_calculator_message_http_error_code, failure.statusCode)

    NetworkFailure.Decoding -> stringResource(R.string.quote_calculator_message_exchangerate_data_invalid)

    NetworkFailure.AppVerificationFailed ->
        stringResource(R.string.quote_calculator_message_app_verification_failed)

    // 前四種只有 AI 供應商會回報，匯率不會產生
    NetworkFailure.InvalidKey,
    NetworkFailure.PermissionDenied,
    NetworkFailure.QuotaExceeded,
    is NetworkFailure.Api,
    NetworkFailure.Unclassified,
    -> stringResource(R.string.quote_calculator_message_suggested_price_unavailable)

    null -> stringResource(R.string.quote_calculator_message_exchange_rate_unavailable)
}
