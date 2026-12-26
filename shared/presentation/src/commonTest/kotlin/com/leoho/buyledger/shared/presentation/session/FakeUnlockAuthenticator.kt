package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticationPurpose
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticator
import com.leoho.buyledger.shared.capabilities.BiometryKind

/** 由測試決定辨識種類與驗證結果的本機驗證 */
internal class FakeUnlockAuthenticator : BiometricAuthenticator {

    /** 裝置目前支援的辨識種類 */
    var kind: BiometryKind = BiometryKind.FACE

    /** 要求驗證時執行的內容 */
    var respond: suspend () -> AuthenticationResult = { AuthenticationResult.SUCCESS }

    /** 依要求順序記下的驗證用途 */
    val purposes: MutableList<BiometricAuthenticationPurpose> = mutableListOf()

    /**
     * 固定可以驗證
     *
     * @return `true`
     */
    override fun isAvailable(): Boolean = true

    /**
     * 測試指定的辨識種類
     *
     * @return [kind]
     */
    override fun biometryKind(): BiometryKind = kind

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
