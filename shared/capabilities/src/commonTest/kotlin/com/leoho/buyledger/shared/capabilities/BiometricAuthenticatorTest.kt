@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.capabilities

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest

/** 測試 [authenticateOrFailure] 交付平台的驗證結果 */
class BiometricAuthenticatorTest {

    /** 驗證平台回報的每種結果原樣回傳，理由原樣交給平台 */
    @Test
    fun authenticateOrFailure_平台回報結果_原樣回傳() = runTest {
        for (expected in AuthenticationResult.entries) {
            // Given
            val reasons = mutableListOf<String>()
            val authenticator = FakeBiometricAuthenticator { reason ->
                reasons += reason
                expected
            }

            // When
            val result = authenticator.authenticateOrFailure("解鎖 App")

            // Then
            assertEquals(expected, result)
            assertEquals(listOf("解鎖 App"), reasons)
        }
    }

    /** 驗證平台丟出錯誤或自行丟出取消時視為驗證失敗 */
    @Test
    fun authenticateOrFailure_平台丟出錯誤_回傳失敗() = runTest {
        for (error in listOf(IllegalStateException("error"), CancellationException("cancelled"))) {
            // Given
            val authenticator = FakeBiometricAuthenticator { throw error }

            // When
            val result = authenticator.authenticateOrFailure("reason")

            // Then
            assertEquals(AuthenticationResult.FAILURE, result)
        }
    }

    /** 驗證呼叫端取消時平台收到取消，呼叫端不會收到驗證結果 */
    @Test
    fun authenticateOrFailure_呼叫端取消_平台收到取消() = runTest {
        // Given
        var isCancelled = false
        var result: AuthenticationResult? = null
        val authenticator = FakeBiometricAuthenticator {
            try {
                awaitCancellation()
            } finally {
                isCancelled = true
            }
        }
        val job = launch { result = authenticator.authenticateOrFailure("reason") }
        runCurrent()

        // When
        job.cancelAndJoin()

        // Then
        assertTrue(isCancelled)
        assertNull(result)
    }

    /**
     * 依腳本回應的本機驗證平台
     *
     * @property script 要求驗證時執行的內容
     */
    private class FakeBiometricAuthenticator(
        private val script: suspend (String) -> AuthenticationResult,
    ) : BiometricAuthenticator {

        /**
         * 固定可以驗證
         *
         * @return `true`
         */
        override fun isAvailable(): Boolean = true

        /**
         * 固定是臉部辨識
         *
         * @return [BiometryKind.FACE_ID]
         */
        override fun biometryKind(): BiometryKind = BiometryKind.FACE_ID

        /**
         * 執行腳本
         *
         * @param reason 驗證理由
         * @return 腳本的結果
         */
        override suspend fun authenticate(reason: String): AuthenticationResult = script(reason)
    }
}
