package com.leoho.buyledger.shared.capabilities

import com.leoho.buyledger.shared.coremodel.callPlatform
import kotlin.coroutines.cancellation.CancellationException

/** 裝置支援的生物辨識種類 */
public enum class BiometryKind {

    /** 臉部辨識 */
    FACE,

    /** 指紋辨識 */
    FINGERPRINT,

    /** 沒有生物辨識硬體或無法判斷種類 */
    UNAVAILABLE,
}

/** 一次本機驗證的結果 */
public enum class AuthenticationResult {

    /** 驗證成功 */
    SUCCESS,

    /** 驗證失敗 */
    FAILURE,

    /** 使用者、系統或 App 取消驗證 */
    CANCELLED,

    /** 裝置沒有設定螢幕鎖定，沒有要求驗證 */
    UNAVAILABLE,
}

/** 要求本機驗證的用途，平台實作依用途決定系統驗證畫面的文字 */
public enum class BiometricAuthenticationPurpose {

    /** 解鎖啟用了 App 鎖定的 App */
    UNLOCK_APP,

    /** 開啟 App 鎖定前確認是使用者本人 */
    ENABLE_APP_LOCK,
}

/** 平台的本機驗證能力；同步成員可能在任何執行緒呼叫，實作不可等待或切換 actor */
public interface BiometricAuthenticator {

    /**
     * 裝置目前能不能進行本機驗證，包含只用裝置密碼
     *
     * @return 可以驗證時為 `true`；裝置沒有設定螢幕鎖定時為 `false`
     */
    public fun isAvailable(): Boolean

    /**
     * 裝置支援的生物辨識種類
     *
     * @return 生物辨識種類
     */
    public fun biometryKind(): BiometryKind

    /**
     * 要求一次本機驗證
     *
     * @param purpose 驗證的用途
     * @return 驗證結果
     */
    public suspend fun authenticate(purpose: BiometricAuthenticationPurpose): AuthenticationResult
}

/**
 * 要求一次本機驗證；裝置沒有設定螢幕鎖定時不要求，平台丟出的錯誤視為驗證失敗
 *
 * @param purpose 驗證的用途
 * @return 驗證結果
 * @throws CancellationException 呼叫端被取消時
 */
public suspend fun BiometricAuthenticator.authenticateOrFailure(
    purpose: BiometricAuthenticationPurpose,
): AuthenticationResult =
    callPlatform(onFailure = { AuthenticationResult.FAILURE }) {
        if (isAvailable()) authenticate(purpose) else AuthenticationResult.UNAVAILABLE
    }
