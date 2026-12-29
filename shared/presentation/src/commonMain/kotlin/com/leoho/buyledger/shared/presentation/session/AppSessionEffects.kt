package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.AppLaunchPreparer
import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticationPurpose
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticator
import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import com.leoho.buyledger.shared.capabilities.TelemetryCollector
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.shared.capabilities.applyConsentOrFailure
import com.leoho.buyledger.shared.capabilities.authenticateOrFailure
import com.leoho.buyledger.shared.capabilities.launchReadiness
import com.leoho.buyledger.shared.capabilities.refreshIfStaleOrFailure
import com.leoho.buyledger.shared.capabilities.resolveOrFailure
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.dropWhile
import kotlinx.coroutines.flow.map
import kotlin.time.Duration
import kotlin.time.Duration.Companion.days

/** App 層級副作用的鍵 */
internal enum class AppSessionEffectKey : EffectKey {

    /** 啟動準備的結果 */
    OBSERVE_LAUNCH,

    /** 保存的 App 鎖定設定 */
    OBSERVE_PROTECTION,

    /** 保存的介面語言 */
    OBSERVE_LANGUAGE,

    /** 保存的收集紀錄選擇 */
    OBSERVE_TELEMETRY_CONSENT,

    /** 關閉後失敗的寫入次數 */
    OBSERVE_LATE_FAILURES,

    /** 讀取生物辨識種類 */
    READ_BIOMETRY,

    /** 補讀之前讀取失敗的帳本內容 */
    RELOAD_FAILED_READS,

    /** 更新幣別清單的快取 */
    REFRESH_CURRENCY_CATALOG,

    /** 解鎖驗證 */
    AUTHENTICATE,

    /** 執行啟動處置 */
    RESOLVE,

    /** 保存同意頁的選擇 */
    SAVE_TELEMETRY_CONSENT,
}

/**
 * 建立 App 層級的副作用
 *
 * @property preparer 平台的啟動準備
 * @property preferencesRepository 讀取保存的設定，並保存同意頁的選擇
 * @property authenticator 解鎖時的本機驗證
 * @property currencyCatalog 資料可以使用之後更新的幣別清單快取
 * @property telemetryCollector 平台收集紀錄的功能
 * @property lateFailureCounts 關閉後失敗、需要告知使用者的寫入總數
 * @property reloadFailedReads 讓之前讀取失敗的帳本查詢再讀一次
 */
internal class AppSessionEffects(
    private val preparer: AppLaunchPreparer,
    private val preferencesRepository: PreferencesRepository,
    private val authenticator: BiometricAuthenticator,
    private val currencyCatalog: CurrencyCatalogProvider,
    private val telemetryCollector: TelemetryCollector,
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
        preparer
            .launchReadiness()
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
     * 訂閱保存的介面語言，設定頁改變後所有視窗一起換
     *
     * @param known 狀態裡目前的語言，和它相同的第一個值不回報
     * @return 訂閱的副作用
     */
    fun observeLanguage(known: PreferredLanguage): Effect<AppSessionIntent> = Effect.Run<AppSessionIntent>(
        key = AppSessionEffectKey.OBSERVE_LANGUAGE,
        cancelInFlight = false,
        failureIntent = null,
    ) {
        preferencesRepository.preferences
            .map { it.language }
            .distinctUntilChanged()
            .dropWhile { it == known }
            .collect { emit(LanguageChanged(it)) }
    }

    /**
     * 訂閱保存的收集紀錄選擇，同意頁與設定頁的改變都從這裡交給平台，所以會依保存的順序套用
     *
     * @param known 狀態裡目前的選擇；和它相同的第一個值平台啟動時已經套用，不再處理
     * @return 訂閱的副作用
     */
    fun observeTelemetryConsent(known: TelemetryConsent): Effect<AppSessionIntent> = Effect.Run<AppSessionIntent>(
        key = AppSessionEffectKey.OBSERVE_TELEMETRY_CONSENT,
        cancelInFlight = false,
        failureIntent = null,
    ) {
        preferencesRepository.preferences
            .map { it.telemetryConsent }
            .distinctUntilChanged()
            .dropWhile { it == known }
            .collect { consent ->
                emit(TelemetryConsentChanged(consent))
                if (!telemetryCollector.applyConsentOrFailure(consent)) {
                    reportLoadFailure("TelemetryConsentNotApplied")
                }
            }
    }

    /**
     * 保存同意頁的選擇
     *
     * @param consent 使用者的選擇
     * @return 寫入的副作用
     */
    fun saveTelemetryConsent(consent: TelemetryConsent): Effect<AppSessionIntent> = Effect.Commit<AppSessionIntent>(
        key = AppSessionEffectKey.SAVE_TELEMETRY_CONSENT,
        failureIntent = TelemetryConsentSaveFailed,
    ) {
        val saved = preferencesRepository.update { it.copy(telemetryConsent = consent) }
        CommitResult.Completed(TelemetryConsentChanged(saved.telemetryConsent))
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
     * 幣別清單的快取過期時重新取得，各畫面之後從快取讀到新的內容
     *
     * 失敗時保留原本的快取，畫面照常使用，下次啟動再試，所以不回報
     *
     * @return 更新的副作用
     */
    fun refreshCurrencyCatalog(): Effect<AppSessionIntent> = Effect.Run<AppSessionIntent>(
        key = AppSessionEffectKey.REFRESH_CURRENCY_CATALOG,
        cancelInFlight = false,
        failureIntent = null,
    ) {
        currencyCatalog.refreshIfStaleOrFailure(CURRENCY_CATALOG_MAX_AGE.inWholeSeconds)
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

    /** 更新的期限 */
    private companion object {

        /** 幣別清單很少改變，快取超過這段時間才重新取得 */
        val CURRENCY_CATALOG_MAX_AGE: Duration = 7.days
    }
}
