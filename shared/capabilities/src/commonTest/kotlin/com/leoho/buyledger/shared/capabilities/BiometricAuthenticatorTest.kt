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

    /** 驗證平台回報的每種結果原樣回傳，每種用途原樣交給平台 */
    @Test
    fun authenticateOrFailure_平台回報結果_原樣回傳() = runTest {
        for (expected in AuthenticationResult.entries) {
            for (purpose in BiometricAuthenticationPurpose.entries) {
                // Given
                val purposes = mutableListOf<BiometricAuthenticationPurpose>()
                val authenticator = FakeBiometricAuthenticator { received ->
                    purposes += received
                    expected
                }

                // When
                val result = authenticator.authenticateOrFailure(purpose)

                // Then
                assertEquals(expected, result)
                assertEquals(listOf(purpose), purposes)
            }
        }
    }

    /** 驗證裝置沒有設定螢幕鎖定時不要求驗證，每種用途都回報不能驗證 */
    @Test
    fun authenticateOrFailure_裝置沒有螢幕鎖定_不要求驗證並回報不能驗證() = runTest {
        for (purpose in BiometricAuthenticationPurpose.entries) {
            // Given
            var requestCount = 0
            val authenticator = FakeBiometricAuthenticator(canAuthenticate = false) {
                requestCount += 1
                AuthenticationResult.SUCCESS
            }

            // When
            val result = authenticator.authenticateOrFailure(purpose)

            // Then
            assertEquals(AuthenticationResult.UNAVAILABLE, result)
            assertEquals(0, requestCount)
        }
    }

    /** 驗證平台丟出錯誤或自行丟出取消時視為驗證失敗 */
    @Test
    fun authenticateOrFailure_平台丟出錯誤_回傳失敗() = runTest {
        for (error in listOf(IllegalStateException("error"), CancellationException("cancelled"))) {
            // Given
            val authenticator = FakeBiometricAuthenticator { throw error }

            // When
            val result = authenticator.authenticateOrFailure(BiometricAuthenticationPurpose.UNLOCK_APP)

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
        val job = launch {
            result = authenticator.authenticateOrFailure(BiometricAuthenticationPurpose.UNLOCK_APP)
        }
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
     * @property canAuthenticate 裝置能不能進行本機驗證
     * @property script 要求驗證時執行的內容
     */
    private class FakeBiometricAuthenticator(
        private val canAuthenticate: Boolean = true,
        private val script: suspend (BiometricAuthenticationPurpose) -> AuthenticationResult,
    ) : BiometricAuthenticator {

        /**
         * 測試指定的值
         *
         * @return 可以驗證時為 `true`
         */
        override fun isAvailable(): Boolean = canAuthenticate

        /**
         * 固定是臉部辨識
         *
         * @return [BiometryKind.FACE]
         */
        override fun biometryKind(): BiometryKind = BiometryKind.FACE

        /**
         * 執行腳本
         *
         * @param purpose 驗證的用途
         * @return 腳本的結果
         */
        override suspend fun authenticate(purpose: BiometricAuthenticationPurpose): AuthenticationResult =
            script(purpose)
    }
}
