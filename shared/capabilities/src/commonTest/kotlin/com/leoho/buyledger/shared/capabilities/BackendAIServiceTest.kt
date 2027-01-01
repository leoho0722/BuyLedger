package com.leoho.buyledger.shared.capabilities

import kotlinx.coroutines.test.runTest
import kotlin.coroutines.cancellation.CancellationException
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse

/** 測試 [BackendAIService] 的值型別與錯誤轉換 */
class BackendAIServiceTest {

    // spectra-scenario: shared-presentation-store / An issued credential in a test failure
    /** 驗證印出發放的憑證時看不到原文 */
    @Test
    fun toString_發放的憑證_不含原文() {
        // Given
        val secret = SecretText("example-token-print")
        val issued = AICredentialIssueResult.Issued(IssuedAICredential("access_token", secret, 3_540))
        val available = AICredentialResult.Available(
            AICredential(AICredentialType.ACCESS_TOKEN, secret),
            AICredentialOrigin.ISSUED,
        )

        // When
        val printed = "$issued $available"

        // Then
        assertFalse(printed.contains("example-token-print"))
    }

    /** 驗證平台丟出一般錯誤或自行丟出取消時，都轉成無法分類的失敗 */
    @Test
    fun issueCredentialOrFailure_平台丟出錯誤_回報無法分類() = runTest {
        for (error in listOf(IllegalStateException("example-failure"), CancellationException("example-cancel"))) {
            // Given
            val service = FakeBackendAIService { throw error }

            // When
            val result = service.issueCredentialOrFailure("anthropic")

            // Then
            assertEquals(AICredentialIssueResult.Failed(NetworkFailure.Unclassified), result)
        }
    }

    /** 驗證取得選單時平台丟出一般錯誤或自行丟出取消，都轉成無法分類的失敗 */
    @Test
    fun fetchModelMenuOrFailure_平台丟出錯誤_回報無法分類() = runTest {
        for (error in listOf(IllegalStateException("example-failure"), CancellationException("example-cancel"))) {
            // Given
            val service = FakeBackendAIService(menu = { throw error })

            // When
            val result = service.fetchModelMenuOrFailure()

            // Then
            assertEquals(AIModelMenuResult.Failed(NetworkFailure.Unclassified), result)
        }
    }
}
