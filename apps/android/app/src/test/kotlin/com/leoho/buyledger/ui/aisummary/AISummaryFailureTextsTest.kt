package com.leoho.buyledger.ui.aisummary

import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryFailure
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試摘要失敗時的說明 */
class AISummaryFailureTextsTest {

    // spectra-scenario: ai-order-summary / Service or transport error
    // spectra-scenario: android-app / A failure maps to the shared categories
    /** 驗證供應商與網路的每一種失敗都有自己的說明，並帶入狀態碼與錯誤代碼 */
    @Test
    fun aiSummaryFailureText_供應商或網路失敗_依類別說明原因() {
        // Given
        val expected = mapOf(
            NetworkFailure.Transport to
                AISummaryFailureText(R.string.ai_summary_message_connection_problem_occurred),
            NetworkFailure.Http(503) to
                AISummaryFailureText(R.string.ai_summary_message_server_error_status_code, listOf(503)),
            NetworkFailure.Decoding to AISummaryFailureText(R.string.ai_summary_message_response_parse_failed),
            NetworkFailure.Api("unavailable") to
                AISummaryFailureText(R.string.ai_summary_message_service_error_code, listOf("unavailable")),
            NetworkFailure.QuotaExceeded to AISummaryFailureText(R.string.ai_summary_message_api_quota_has),
            NetworkFailure.InvalidKey to
                AISummaryFailureText(R.string.ai_summary_message_ai_service_authentication_failed),
            NetworkFailure.PermissionDenied to
                AISummaryFailureText(R.string.ai_summary_message_ai_service_authentication_failed),
            NetworkFailure.AppVerificationFailed to
                AISummaryFailureText(R.string.ai_summary_message_app_verification_failed),
            NetworkFailure.Unclassified to AISummaryFailureText(R.string.ai_summary_message_summary_failed_try),
        )

        // When
        val texts = expected.keys.associateWith { aiSummaryFailureText(AISummaryFailure.Service(it)) }

        // Then
        assertEquals(expected, texts)
    }

    // spectra-scenario: content-truthfulness / AI summary failure hides configuration identifiers
    /** 驗證沒有送達供應商、自己的金鑰被拒絕與沒有內容時各有說明，不提到內部設定的名稱 */
    @Test
    fun aiSummaryFailureText_不是服務回報的失敗_各有自己的說明() {
        // Given
        val expected = mapOf(
            AISummaryFailure.NotOffered to AISummaryFailureText(R.string.ai_summary_message_summaries_unavailable),
            AISummaryFailure.OwnKeyRejected to AISummaryFailureText(R.string.ai_summary_message_own_key_rejected),
            AISummaryFailure.EmptySummary to AISummaryFailureText(R.string.ai_summary_message_summary_failed_try),
        )

        // When
        val texts = expected.keys.associateWith(::aiSummaryFailureText)

        // Then
        assertEquals(expected, texts)
    }
}
