package com.leoho.buyledger.platform.biometrics

import androidx.annotation.StringRes
import androidx.appcompat.app.AppCompatActivity
import androidx.biometric.BiometricPrompt
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.leoho.buyledger.platform.ActivityRequest
import com.leoho.buyledger.shared.capabilities.AuthenticationResult

/**
 * 一次系統驗證；`null` 代表畫面不會再回來，驗證已經取消
 *
 * @property titleId 系統驗證畫面的標題
 * @property turn 告知系統的驗證開始與結束的對象
 */
internal class BiometricRequest(@param:StringRes private val titleId: Int, private val turn: PromptTurn) :
    ActivityRequest<AuthenticationResult> {

    /** 目前接著的 Activity 與它的驗證；沒有接著或已經有結果時為 `null` */
    private var session: Session? = null

    /**
     * 接到一個 Activity，第一次才顯示系統的驗證畫面
     *
     * 旋轉時系統的驗證畫面留著，重新建立 [BiometricPrompt] 就會改由新的 Activity 收結果
     *
     * @param activity 目前的 Activity
     * @param isFirstConnection 是不是第一次
     * @param report 回報結果
     */
    override fun connect(
        activity: AppCompatActivity,
        isFirstConnection: Boolean,
        report: (AuthenticationResult?) -> Unit,
    ) {
        if (isFirstConnection) {
            // 狀態已經保存時加不進驗證用的 Fragment，也不會有任何回報
            if (activity.supportFragmentManager.isStateSaved) {
                report(null)
                return
            }
            // 上一次驗證的 Fragment 在回報結果之後才移除，沒有移除完時會被這一次沿用，接著一起取消
            activity.supportFragmentManager.executePendingTransactions()
        }
        val callback = PromptCallback { result ->
            endSession()
            report(result)
            turn.promptEnded()
        }
        val prompt = BiometricPrompt(activity, activity.mainExecutor, callback)
        session = Session(activity, prompt, report).also(activity.lifecycle::addObserver)
        if (isFirstConnection) {
            val information = BiometricPrompt.PromptInfo
                .Builder()
                .setTitle(activity.getString(titleId))
                .setAllowedAuthenticators(ALLOWED_AUTHENTICATORS)
                .build()
            prompt.authenticate(information)
            // 結果排進主執行緒的佇列才送達，不會早於這裡；放在後面，開始失敗時才不會一直等不到結束
            turn.promptStarted()
            activity.promptLifetime.turn = turn
        }
    }

    /**
     * 放開目前的 Activity；不是因為旋轉等設定改變時，系統的驗證畫面不會留著，所以取消並結束等待
     *
     * 取消之後系統仍會回報一次，那時 [turn] 才結束
     */
    override fun disconnect() {
        val session = endSession() ?: return
        if (session.activity.isChangingConfigurations) return
        session.prompt.cancelAuthentication()
        session.report(null)
    }

    /**
     * 不再接收目前這個 Activity 的驗證結果
     *
     * @return 原本接著的驗證；沒有接著或已經有結果時為 `null`
     */
    private fun endSession(): Session? {
        val ended = session ?: return null
        session = null
        ended.activity.lifecycle.removeObserver(ended)
        return ended
    }

    /**
     * 接著一個 Activity 期間的驗證
     *
     * 使用者離開畫面時系統會取消驗證，但回到畫面才回報，所以離開時就結束等待，回來後才能再要求一次
     *
     * @property activity 目前的 Activity
     * @property prompt 接收結果與取消驗證的物件
     * @property report 回報結果
     */
    private inner class Session(
        val activity: AppCompatActivity,
        val prompt: BiometricPrompt,
        val report: (AuthenticationResult?) -> Unit,
    ) : DefaultLifecycleObserver {

        /**
         * 使用者離開畫面；旋轉等設定改變也會經過這裡，那時不取消
         *
         * @param owner 目前的 Activity
         */
        override fun onStop(owner: LifecycleOwner) {
            disconnect()
        }
    }
}

/**
 * 把系統的回報換成驗證結果
 *
 * 辨識一次不符合時系統會讓使用者再試，驗證還沒結束，所以不處理 `onAuthenticationFailed`
 *
 * @property onFinish 驗證結束時執行一次，參數是驗證結果
 */
internal class PromptCallback(private val onFinish: (AuthenticationResult) -> Unit) :
    BiometricPrompt.AuthenticationCallback() {

    /**
     * 通過驗證
     *
     * @param result 不使用，任何一種驗證方式都可以
     */
    override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
        onFinish(AuthenticationResult.SUCCESS)
    }

    /**
     * 驗證結束而且沒有通過
     *
     * @param errorCode [BiometricPrompt] 的 `ERROR_*`
     * @param errString 不使用，系統的畫面已經顯示過
     */
    override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
        onFinish(authenticationResult(errorCode))
    }
}

/** 這個 Activity 的 [PromptLifetime]，還沒有時建立 */
private val AppCompatActivity.promptLifetime: PromptLifetime
    get() = ViewModelProvider.create(this, viewModelFactory { initializer { PromptLifetime() } })[PromptLifetime::class]

/**
 * 把系統的錯誤換成驗證結果
 *
 * @param errorCode [BiometricPrompt] 的 `ERROR_*`
 * @return 使用者或系統取消時是 [AuthenticationResult.CANCELLED]，其他是 [AuthenticationResult.FAILURE]
 */
internal fun authenticationResult(errorCode: Int): AuthenticationResult = when (errorCode) {
    BiometricPrompt.ERROR_USER_CANCELED,
    BiometricPrompt.ERROR_NEGATIVE_BUTTON,
    BiometricPrompt.ERROR_CANCELED,
    -> AuthenticationResult.CANCELLED

    else -> AuthenticationResult.FAILURE
}
