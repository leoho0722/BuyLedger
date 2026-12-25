package com.leoho.buyledger.shared.presentation.settings

import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticationPurpose
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticator
import com.leoho.buyledger.shared.capabilities.BiometryKind

/** 由測試決定結果的本機驗證 */
internal class FakeBiometricAuthenticator : BiometricAuthenticator {

    /** 裝置現在能不能進行本機驗證 */
    var canAuthenticate = true

    /** 要求驗證時執行的內容 */
    var respond: suspend () -> AuthenticationResult = { AuthenticationResult.SUCCESS }

    /** 依要求順序記下的驗證用途 */
    val purposes = mutableListOf<BiometricAuthenticationPurpose>()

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
     * 記下用途，再執行 [respond]
     *
     * @param purpose 驗證的用途
     * @return [respond] 的結果
     */
    override suspend fun authenticate(purpose: BiometricAuthenticationPurpose): AuthenticationResult {
        purposes.add(purpose)
        return respond()
    }
}
