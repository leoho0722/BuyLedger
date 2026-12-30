@file:Suppress("ktlint:standard:filename")

package com.leoho.buyledger.ui.aisummary

import androidx.annotation.StringRes
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.presentation.aisummary.AiSummaryFailure

/**
 * 摘要失敗時顯示的說明
 *
 * @property messageId 說明的字串資源
 * @property arguments 填入說明的內容，例如狀態碼
 */
internal data class AiSummaryFailureText(@param:StringRes val messageId: Int, val arguments: List<Any> = emptyList())

/**
 * 摘要失敗的原因要顯示的說明
 *
 * 說明不提到內部設定的名稱；只有自己的金鑰被拒絕時，使用者能在 App 裡解決
 *
 * @param failure 失敗的原因
 * @return 說明與填入說明的內容
 */
internal fun aiSummaryFailureText(failure: AiSummaryFailure): AiSummaryFailureText = when (failure) {
    is AiSummaryFailure.Service -> serviceFailureText(failure.failure)
    AiSummaryFailure.NotOffered -> AiSummaryFailureText(R.string.ai_summary_message_summaries_unavailable)
    AiSummaryFailure.OwnKeyRejected -> AiSummaryFailureText(R.string.ai_summary_message_own_key_rejected)
    AiSummaryFailure.EmptySummary -> AiSummaryFailureText(R.string.ai_summary_message_summary_failed_try)
}

/**
 * 供應商或網路回報的失敗要顯示的說明
 *
 * @param failure 失敗的類別
 * @return 說明與填入說明的內容
 */
private fun serviceFailureText(failure: NetworkFailure): AiSummaryFailureText = when (failure) {
    NetworkFailure.Transport -> AiSummaryFailureText(R.string.ai_summary_message_connection_problem_occurred)

    is NetworkFailure.Http ->
        AiSummaryFailureText(R.string.ai_summary_message_server_error_status_code, listOf(failure.statusCode))

    NetworkFailure.Decoding -> AiSummaryFailureText(R.string.ai_summary_message_response_parse_failed)

    is NetworkFailure.Api ->
        AiSummaryFailureText(R.string.ai_summary_message_service_error_code, listOf(failure.code))

    NetworkFailure.QuotaExceeded -> AiSummaryFailureText(R.string.ai_summary_message_api_quota_has)

    NetworkFailure.InvalidKey, NetworkFailure.PermissionDenied ->
        AiSummaryFailureText(R.string.ai_summary_message_ai_service_authentication_failed)

    NetworkFailure.AppVerificationFailed ->
        AiSummaryFailureText(R.string.ai_summary_message_app_verification_failed)

    NetworkFailure.Unclassified -> AiSummaryFailureText(R.string.ai_summary_message_summary_failed_try)
}
