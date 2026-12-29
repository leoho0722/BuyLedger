package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.AppLaunchPreparer
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticator
import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.capabilities.TelemetryCollector
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import kotlinx.coroutines.flow.StateFlow

/**
 * 啟動階段、App 鎖定、介面語言、收集紀錄的同意、失敗寫入通知與啟動後更新幣別清單的邏輯
 *
 * @property preparer 平台的啟動準備
 * @property preferencesRepository 讀取保存的設定，並保存同意頁的選擇
 * @property authenticator 解鎖時的本機驗證
 * @property currencyCatalog 資料可以使用之後更新的幣別清單快取
 * @property telemetryCollector 平台收集紀錄的功能
 * @property lateFailureCounts 關閉後失敗、需要告知使用者的寫入總數
 * @property reloadFailedReads 讓之前讀取失敗的帳本查詢再讀一次
 */
internal class AppSessionReducer(
    private val preparer: AppLaunchPreparer,
    private val preferencesRepository: PreferencesRepository,
    private val authenticator: BiometricAuthenticator,
    private val currencyCatalog: CurrencyCatalogProvider,
    private val telemetryCollector: TelemetryCollector,
    private val lateFailureCounts: StateFlow<Long>,
    private val reloadFailedReads: () -> Unit,
) : Reducer<AppSessionState, AppSessionIntent, AppSessionOutput> {

    /** 建立副作用 */
    private val effects = AppSessionEffects(
        preparer,
        preferencesRepository,
        authenticator,
        currencyCatalog,
        telemetryCollector,
        lateFailureCounts,
        reloadFailedReads,
    )

    /**
     * 第一個畫面的狀態：啟用 App 鎖定時一開始就鎖住
     *
     * @return 依平台目前知道的啟動結果與保存的設定算出的狀態
     */
    override fun initialState(): AppSessionState {
        val preferences = preferencesRepository.current()
        val isProtected = preferences.isBiometricUnlockEnabled
        val state = AppSessionState(
            phase = LaunchPhase.Preparing(isUpdatingData = false),
            lock = AppLockState(
                isEnabled = isProtected,
                isLocked = isProtected,
                isAuthenticating = false,
                hasFailedAuthentication = false,
                isScreenLockMissing = false,
                biometryKind = authenticator.biometryKind(),
            ),
            language = preferences.language,
            telemetryConsent = preferences.telemetryConsent,
            legacyData = null,
            lateFailureCount = lateFailureCounts.value,
        )
        return state.receivingReadiness(preparer.currentReadiness())
    }

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態與要啟動的副作用
     */
    override fun reduce(
        state: AppSessionState,
        intent: AppSessionIntent,
    ): Next<AppSessionState, AppSessionIntent, AppSessionOutput> = when (intent) {
        Started -> Next(
            state,
            effects = listOfNotNull(
                effects.observeLaunch(state.launchReadiness()),
                effects.observeProtection(state.lock.isEnabled),
                effects.observeLanguage(state.language),
                effects.observeTelemetryConsent(state.telemetryConsent),
                effects.observeLateFailures(state.lateFailureCount),
                // 第一個狀態就可以使用時，之後不會再有階段的改變
                if (state.phase == LaunchPhase.DataAvailable) effects.refreshCurrencyCatalog() else null,
            ),
        )

        is AppSessionIntent.ScenePhaseChanged -> changeScenePhase(state, intent.phase)

        AppSessionIntent.UnlockRequested -> next(state.requestingUnlock())

        is AppSessionIntent.TelemetryConsentChosen -> chooseTelemetryConsent(state, intent.isAllowed)

        is AppSessionIntent.ResolutionSelected -> next(state.selectingResolution(intent.code))

        AppSessionIntent.ResolutionConfirmed -> next(state.confirmingResolution())

        AppSessionIntent.ConfirmationDismissed -> Next(state.dismissingConfirmation())

        AppSessionIntent.MigrationStatusRequested -> next(state.requestingMigrationStatus())

        AppSessionIntent.MigrationStatusClosed -> Next(state.closingMigrationStatus())

        is AppSessionIntent.LateFailureNoticeDismissed -> Next(dismissNotice(state, intent.shownCount))

        is ReadinessReceived -> receiveReadiness(state, intent.readiness)

        is ProtectionChanged -> Next(state.changingProtection(intent.isEnabled))

        is LanguageChanged -> Next(state.copy(language = intent.language))

        is TelemetryConsentChanged -> Next(state.copy(telemetryConsent = intent.consent))

        TelemetryConsentSaveFailed -> Next(state.copy(telemetryConsent = TelemetryConsent.UNDECIDED))

        is LateFailureCountChanged -> Next(state.copy(lateFailureCount = intent.count))

        is UnlockFinished -> next(state.finishingAuthentication(intent.result))

        is BiometryKindRead -> Next(state.copy(lock = state.lock.copy(biometryKind = intent.kind)))

        ResolutionFailed -> Next(state.failingResolution())
    }

    /**
     * 套用平台送出的啟動準備結果，資料變成可以使用時要求更新幣別清單
     *
     * 主內容已經出現之後再收到相同的階段時不重複要求
     *
     * @param state 目前的狀態
     * @param readiness 目前的結果
     * @return 新的狀態與要啟動的副作用
     */
    private fun receiveReadiness(
        state: AppSessionState,
        readiness: LaunchReadiness,
    ): Next<AppSessionState, AppSessionIntent, AppSessionOutput> {
        val next = state.receivingReadiness(readiness)
        val becomesAvailable = state.phase != LaunchPhase.DataAvailable && next.phase == LaunchPhase.DataAvailable
        return Next(next, effects = if (becomesAvailable) listOf(effects.refreshCurrencyCatalog()) else emptyList())
    }

    /**
     * 套用場景階段的改變，回到前景時一併重新讀取生物辨識種類，並補讀之前讀取失敗的帳本內容
     *
     * 資料可以使用之前不補讀：建立查詢會開啟資料庫
     *
     * @param state 目前的狀態
     * @param scenePhase 目前的場景階段
     * @return 新的狀態與要啟動的副作用
     */
    private fun changeScenePhase(
        state: AppSessionState,
        scenePhase: SessionScenePhase,
    ): Next<AppSessionState, AppSessionIntent, AppSessionOutput> {
        val step = state.changingScenePhase(scenePhase)
        if (scenePhase != SessionScenePhase.ACTIVE) return next(step)

        val refresh = mutableListOf(effects.readBiometry())
        if (state.phase == LaunchPhase.DataAvailable) refresh += effects.reloadAfterFailures()
        return next(step, refresh)
    }

    /**
     * 採用同意頁的選擇：畫面立刻離開同意頁，接著保存
     *
     * @param state 目前的狀態
     * @param isAllowed 是否同意
     * @return 新的狀態與寫入的副作用；已經選過時狀態不變
     */
    private fun chooseTelemetryConsent(
        state: AppSessionState,
        isAllowed: Boolean,
    ): Next<AppSessionState, AppSessionIntent, AppSessionOutput> {
        if (state.telemetryConsent != TelemetryConsent.UNDECIDED) return Next(state)

        val consent = if (isAllowed) TelemetryConsent.GRANTED else TelemetryConsent.DENIED
        return Next(state.copy(telemetryConsent = consent), effects = listOf(effects.saveTelemetryConsent(consent)))
    }

    /**
     * 把一步規則的結果交給 Store
     *
     * @param step 規則的結果
     * @param before 要先啟動的其他副作用
     * @return 新的狀態與要啟動的副作用
     */
    private fun next(
        step: SessionStep,
        before: List<Effect<AppSessionIntent>> = emptyList(),
    ): Next<AppSessionState, AppSessionIntent, AppSessionOutput> =
        Next(step.state, effects = before + listOfNotNull(step.action?.let(effects::perform)))

    /**
     * 記下使用者看過的失敗數量
     *
     * @param state 目前的狀態
     * @param shownCount 顯示通知時的總數
     * @return 新的狀態；已經看過的數量不會減少
     */
    private fun dismissNotice(state: AppSessionState, shownCount: Long): AppSessionState = state.copy(
        dismissedLateFailureCount = maxOf(state.dismissedLateFailureCount, minOf(shownCount, state.lateFailureCount)),
    )
}
