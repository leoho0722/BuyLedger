package com.leoho.buyledger.platform.biometrics

import android.content.pm.PackageManager
import androidx.biometric.BiometricPrompt
import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.BiometryKind
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試怎麼由裝置的硬體與系統的回報判斷生物辨識的種類與結果 */
class BiometricRulesTest {

    // spectra-scenario: app-lock / An Android device with face recognition only
    /** 驗證有指紋硬體時是指紋，只有臉部硬體時是臉部，都沒有時是無法使用 */
    @Test
    fun biometryKind_裝置的硬體_有指紋時以指紋為準() {
        // Given
        val fingerprint = PackageManager.FEATURE_FINGERPRINT
        val face = PackageManager.FEATURE_FACE
        val devices = listOf(setOf(fingerprint), setOf(face), setOf(fingerprint, face), emptySet())

        // When
        val kinds = devices.map { features -> biometryKind { it in features } }

        // Then
        val expected = listOf(
            BiometryKind.FINGERPRINT,
            BiometryKind.FACE,
            BiometryKind.FINGERPRINT,
            BiometryKind.UNAVAILABLE,
        )
        assertEquals(expected, kinds)
    }

    /** 驗證使用者與系統取消時是取消，次數過多、逾時與沒有登記等其他錯誤是失敗 */
    @Test
    fun authenticationResult_系統的錯誤_只有取消算是取消() {
        // Given
        val cancellations = listOf(
            BiometricPrompt.ERROR_USER_CANCELED,
            BiometricPrompt.ERROR_NEGATIVE_BUTTON,
            BiometricPrompt.ERROR_CANCELED,
        )
        val failures = listOf(
            BiometricPrompt.ERROR_LOCKOUT,
            BiometricPrompt.ERROR_LOCKOUT_PERMANENT,
            BiometricPrompt.ERROR_TIMEOUT,
            BiometricPrompt.ERROR_NO_BIOMETRICS,
            BiometricPrompt.ERROR_NO_DEVICE_CREDENTIAL,
            BiometricPrompt.ERROR_HW_UNAVAILABLE,
        )

        // When
        val cancellationResults = cancellations.map(::authenticationResult).distinct()
        val failureResults = failures.map(::authenticationResult).distinct()

        // Then
        assertEquals(listOf(AuthenticationResult.CANCELLED), cancellationResults)
        assertEquals(listOf(AuthenticationResult.FAILURE), failureResults)
    }

    /** 驗證通過時回報成功，系統的錯誤依種類回報失敗或取消，每次驗證只回報一次 */
    @Test
    fun promptCallback_驗證結束_回報成功失敗或取消() {
        // Given
        val success = BiometricPrompt.AuthenticationResult(null, BiometricPrompt.AUTHENTICATION_RESULT_TYPE_BIOMETRIC)
        val endings = listOf<(PromptCallback) -> Unit>(
            { it.onAuthenticationSucceeded(success) },
            { it.onAuthenticationError(BiometricPrompt.ERROR_LOCKOUT, "") },
            { it.onAuthenticationError(BiometricPrompt.ERROR_USER_CANCELED, "") },
        )

        // When
        val results = endings.map { end ->
            val reported = mutableListOf<AuthenticationResult>()
            end(PromptCallback { reported += it })
            reported.toList()
        }

        // Then
        val expected = listOf(
            AuthenticationResult.SUCCESS,
            AuthenticationResult.FAILURE,
            AuthenticationResult.CANCELLED,
        )
        assertEquals(expected.map { listOf(it) }, results)
    }

    /** 驗證辨識一次不符合時不回報結果，接著通過才回報成功 */
    @Test
    fun promptCallback_辨識一次不符合_等到通過才回報() {
        // Given
        val results = mutableListOf<AuthenticationResult>()
        val callback = PromptCallback { results += it }

        // When
        callback.onAuthenticationFailed()
        val resultsBeforeSuccess = results.toList()
        callback.onAuthenticationSucceeded(
            BiometricPrompt.AuthenticationResult(null, BiometricPrompt.AUTHENTICATION_RESULT_TYPE_DEVICE_CREDENTIAL),
        )

        // Then
        assertEquals(emptyList(), resultsBeforeSuccess)
        assertEquals(listOf(AuthenticationResult.SUCCESS), results)
    }
}
