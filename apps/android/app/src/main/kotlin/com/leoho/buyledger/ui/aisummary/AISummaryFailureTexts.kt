@file:Suppress("ktlint:standard:filename")

package com.leoho.buyledger.ui.aisummary

import androidx.annotation.StringRes
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryFailure

/**
 * 摘要失敗時顯示的說明
 *
 * @property messageId 說明的字串資源
 * @property arguments 填入說明的內容，例如狀態碼
 */
internal data class AISummaryFailureText(@param:StringRes val messageId: Int, val arguments: List<Any> = emptyList())

/**
 * 摘要失敗的原因要顯示的說明
 *
 * 說明不提到內部設定的名稱；只有自己的金鑰被拒絕時，使用者能在 App 裡解決
 *
 * @param failure 失敗的原因
 * @return 說明與填入說明的內容
 */
internal fun aiSummaryFailureText(failure: AISummaryFailure): AISummaryFailureText = when (failure) {
    is AISummaryFailure.Service -> serviceFailureText(failure.failure)
    AISummaryFailure.NotOffered -> AISummaryFailureText(R.string.ai_summary_message_summaries_unavailable)
    AISummaryFailure.OwnKeyRejected -> AISummaryFailureText(R.string.ai_summary_message_own_key_rejected)
    AISummaryFailure.EmptySummary -> AISummaryFailureText(R.string.ai_summary_message_summary_failed_try)
}

/**
 * 供應商或網路回報的失敗要顯示的說明
 *
 * @param failure 失敗的類別
 * @return 說明與填入說明的內容
 */
private fun serviceFailureText(failure: NetworkFailure): AISummaryFailureText = when (failure) {
    NetworkFailure.Transport -> AISummaryFailureText(R.string.ai_summary_message_connection_problem_occurred)

    is NetworkFailure.Http ->
        AISummaryFailureText(R.string.ai_summary_message_server_error_status_code, listOf(failure.statusCode))

    NetworkFailure.Decoding -> AISummaryFailureText(R.string.ai_summary_message_response_parse_failed)

    is NetworkFailure.Api ->
        AISummaryFailureText(R.string.ai_summary_message_service_error_code, listOf(failure.code))

    NetworkFailure.QuotaExceeded -> AISummaryFailureText(R.string.ai_summary_message_api_quota_has)

    NetworkFailure.InvalidKey, NetworkFailure.PermissionDenied ->
        AISummaryFailureText(R.string.ai_summary_message_ai_service_authentication_failed)

    NetworkFailure.AppVerificationFailed ->
        AISummaryFailureText(R.string.ai_summary_message_app_verification_failed)

    NetworkFailure.Unclassified -> AISummaryFailureText(R.string.ai_summary_message_summary_failed_try)
}
