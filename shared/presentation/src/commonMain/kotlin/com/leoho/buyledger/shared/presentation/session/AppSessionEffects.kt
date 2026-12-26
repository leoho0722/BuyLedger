package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.AppLaunchPreparer
import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticationPurpose
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticator
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.capabilities.authenticateOrFailure
import com.leoho.buyledger.shared.capabilities.launchReadiness
import com.leoho.buyledger.shared.capabilities.resolveOrFailure
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.dropWhile
import kotlinx.coroutines.flow.map

/** App 層級副作用的鍵 */
internal enum class AppSessionEffectKey : EffectKey {

    /** 啟動準備的結果 */
    OBSERVE_LAUNCH,

    /** 保存的 App 鎖定設定 */
    OBSERVE_PROTECTION,

    /** 關閉後失敗的寫入次數 */
    OBSERVE_LATE_FAILURES,

    /** 讀取生物辨識種類 */
    READ_BIOMETRY,

    /** 補讀之前讀取失敗的帳本內容 */
    RELOAD_FAILED_READS,

    /** 解鎖驗證 */
    AUTHENTICATE,

    /** 執行啟動處置 */
    RESOLVE,
}

/**
 * 建立 App 層級的副作用
 *
 * @property preparer 平台的啟動準備
 * @property preferencesRepository 讀取 App 鎖定設定
 * @property authenticator 解鎖時的本機驗證
 * @property lateFailureCounts 關閉後失敗、需要告知使用者的寫入總數
 * @property reloadFailedReads 讓之前讀取失敗的帳本查詢再讀一次
 */
internal class AppSessionEffects(
    private val preparer: AppLaunchPreparer,
    private val preferencesRepository: PreferencesRepository,
    private val authenticator: BiometricAuthenticator,
    private val lateFailureCounts: StateFlow<Long>,
    private val reloadFailedReads: () -> Unit,
) {

    /**
     * 開始啟動準備並接收結果
     *
     * @param known 狀態裡目前的結果，和它相同的第一個結果不回報，否則會蓋掉使用者剛開始的處置
     * @return 持續接收的副作用
     */
    fun observeLaunch(known: LaunchReadiness): Effect<AppSessionIntent> = Effect.Run<AppSessionIntent>(
        key = AppSessionEffectKey.OBSERVE_LAUNCH,
        cancelInFlight = false,
        failureIntent = null,
    ) {
        var last = known
        preparer.launchReadiness()
            .dropWhile { it == known }
            .collect { readiness ->
                last = readiness
                emit(ReadinessReceived(readiness))
            }
        // 平台在還不能使用資料時就返回，畫面會停住
        if (last !is LaunchReadiness.DataAvailable && last != LaunchReadiness.RelaunchRequired) {
            reportLoadFailure("LaunchPreparationEnded")
        }
    }

    /**
     * 訂閱保存的 App 鎖定設定
     *
     * @param known 狀態裡目前的值，和它相同的第一個值不回報
     * @return 訂閱的副作用
     */
    fun observeProtection(known: Boolean): Effect<AppSessionIntent> = Effect.Run<AppSessionIntent>(
        key = AppSessionEffectKey.OBSERVE_PROTECTION,
        cancelInFlight = false,
        failureIntent = null,
    ) {
        preferencesRepository.preferences
            .map { it.isBiometricUnlockEnabled }
            .distinctUntilChanged()
            .dropWhile { it == known }
            .collect { emit(ProtectionChanged(it)) }
    }

    /**
     * 訂閱關閉後失敗的寫入次數
     *
     * @param known 狀態裡目前的次數，和它相同的第一個值不回報
     * @return 訂閱的副作用
     */
    fun observeLateFailures(known: Long): Effect<AppSessionIntent> = Effect.Run<AppSessionIntent>(
        key = AppSessionEffectKey.OBSERVE_LATE_FAILURES,
        cancelInFlight = false,
        failureIntent = null,
    ) {
        lateFailureCounts
            .dropWhile { it == known }
            .collect { emit(LateFailureCountChanged(it)) }
    }

    /**
     * 讀取裝置支援的生物辨識種類，使用者可能在系統設定改過
     *
     * @return 讀取的副作用
     */
    fun readBiometry(): Effect<AppSessionIntent> = Effect.Run<AppSessionIntent>(
        key = AppSessionEffectKey.READ_BIOMETRY,
        cancelInFlight = true,
        failureIntent = null,
    ) {
        emit(BiometryKindRead(authenticator.biometryKind()))
    }

    /**
     * 讓之前讀取失敗的帳本內容再讀一次，結果由各畫面的訂閱收到
     *
     * @return 補讀的副作用
     */
    fun reloadAfterFailures(): Effect<AppSessionIntent> = Effect.Run<AppSessionIntent>(
        key = AppSessionEffectKey.RELOAD_FAILED_READS,
        cancelInFlight = false,
        failureIntent = null,
    ) {
        reloadFailedReads()
    }

    /**
     * 啟動一步規則要求的工作
     *
     * @param action 要做的事
     * @return 解鎖驗證或啟動處置的副作用
     */
    fun perform(action: SessionAction): Effect<AppSessionIntent> = when (action) {
        SessionAction.Authenticate -> authenticate()
        is SessionAction.Resolve -> resolve(action)
    }

    /**
     * 要求一次解鎖驗證
     *
     * @return 驗證的副作用
     */
    private fun authenticate(): Effect<AppSessionIntent> = Effect.Run<AppSessionIntent>(
        key = AppSessionEffectKey.AUTHENTICATE,
        cancelInFlight = false,
        failureIntent = UnlockFinished(AuthenticationResult.FAILURE),
    ) {
        emit(UnlockFinished(authenticator.authenticateOrFailure(BiometricAuthenticationPurpose.UNLOCK_APP)))
    }

    /**
     * 執行啟動處置
     *
     * 處置可能搬移或還原資料檔案，開始後要做完，所以是寫入副作用。做完時一併取得平台目前的結果：
     * 它和持續送來的結果不保證先後，只標記做完的話，畫面會先回到執行前的內容
     *
     * @param action 要執行的處置
     * @return 執行的副作用
     */
    private fun resolve(action: SessionAction.Resolve): Effect<AppSessionIntent> = Effect.Commit<AppSessionIntent>(
        key = AppSessionEffectKey.RESOLVE,
        failureIntent = ResolutionFailed,
    ) {
        if (preparer.resolveOrFailure(action.code, action.explanation)) {
            CommitResult.Completed(ReadinessReceived(preparer.currentReadiness()))
        } else {
            CommitResult.Failed(ResolutionFailed, "LaunchResolutionFailed")
        }
    }
}
