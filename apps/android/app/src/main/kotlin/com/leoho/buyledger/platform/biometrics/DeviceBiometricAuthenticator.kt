package com.leoho.buyledger.platform.biometrics

import android.content.Context
import android.content.pm.PackageManager
import androidx.annotation.StringRes
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricManager.Authenticators.BIOMETRIC_STRONG
import androidx.biometric.BiometricManager.Authenticators.DEVICE_CREDENTIAL
import com.leoho.buyledger.R
import com.leoho.buyledger.platform.ActivityBridge
import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticationPurpose
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticator
import com.leoho.buyledger.shared.capabilities.BiometryKind
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** 可以用來驗證的方式：生物辨識，或裝置的 PIN、圖案與密碼 */
internal const val ALLOWED_AUTHENTICATORS = BIOMETRIC_STRONG or DEVICE_CREDENTIAL

/**
 * 以系統的驗證畫面確認是使用者本人
 *
 * @property context application context
 * @property activityBridge 取得目前 Activity 的途徑，驗證畫面顯示在它上面
 */
class DeviceBiometricAuthenticator(
    private val context: Context,
    private val activityBridge: ActivityBridge,
) : BiometricAuthenticator {

    /** 讓前後兩次要求依序顯示驗證畫面 */
    private val turns = PromptTurns()

    /**
     * 裝置目前能不能驗證
     *
     * @return 登記過生物辨識或設定了螢幕鎖定時為 `true`
     */
    override fun isAvailable(): Boolean =
        BiometricManager.from(context).canAuthenticate(ALLOWED_AUTHENTICATORS) == BiometricManager.BIOMETRIC_SUCCESS

    /**
     * 裝置支援的生物辨識種類，用來決定畫面的文字與圖示
     *
     * @return 生物辨識種類
     */
    override fun biometryKind(): BiometryKind = biometryKind(context.packageManager::hasSystemFeature)

    /**
     * 顯示系統的驗證畫面並等待結果；目前沒有畫面時視為取消
     *
     * 呼叫端被取消時立刻返回，但系統的驗證還要一段時間才結束，下一次要求會等到那時才顯示
     *
     * @param purpose 驗證的用途
     * @return 驗證結果
     */
    override suspend fun authenticate(purpose: BiometricAuthenticationPurpose): AuthenticationResult =
        withContext(Dispatchers.Main.immediate) {
            turns.withTurn { turn -> activityBridge.request(BiometricRequest(purpose.titleId, turn)) }
                ?: AuthenticationResult.CANCELLED
        }
}

/**
 * 由裝置的硬體判斷生物辨識的種類；系統不告訴 App 使用者登記的是哪一種，兩種都有時以指紋為準
 *
 * @param hasFeature 裝置有沒有一項硬體，參數是 [PackageManager] 的 `FEATURE_*`
 * @return 生物辨識種類；都沒有時是 [BiometryKind.UNAVAILABLE]
 */
internal fun biometryKind(hasFeature: (String) -> Boolean): BiometryKind = when {
    hasFeature(PackageManager.FEATURE_FINGERPRINT) -> BiometryKind.FINGERPRINT
    hasFeature(PackageManager.FEATURE_FACE) -> BiometryKind.FACE
    else -> BiometryKind.UNAVAILABLE
}

/** 系統驗證畫面的標題 */
@get:StringRes
private val BiometricAuthenticationPurpose.titleId: Int
    get() = when (this) {
        BiometricAuthenticationPurpose.UNLOCK_APP -> R.string.settings_preference_label_authenticate_unlock_app
        BiometricAuthenticationPurpose.ENABLE_APP_LOCK -> R.string.app_lock_prompt_enable
    }
