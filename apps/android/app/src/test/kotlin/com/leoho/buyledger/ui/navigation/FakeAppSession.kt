package com.leoho.buyledger.ui.navigation

import com.leoho.buyledger.shared.capabilities.BiometryKind
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.shared.presentation.session.AppLockState
import com.leoho.buyledger.shared.presentation.session.AppSessionIntent
import com.leoho.buyledger.shared.presentation.session.AppSessionState
import com.leoho.buyledger.shared.presentation.session.LaunchPhase
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/**
 * 代替 App 層級的 Store，只處理啟動階段、鎖定、失敗次數與看過通知
 *
 * @param phase 一開始的啟動階段
 */
internal class FakeAppSession(phase: LaunchPhase = LaunchPhase.DataAvailable) {

    /** 收到的意圖 */
    val received = mutableListOf<AppSessionIntent>()

    /** 啟動階段 */
    var phase: LaunchPhase = phase
        set(value) {
            field = value
            mutableState.value = makeState()
        }

    /** 是否鎖定 */
    var isLocked = false
        set(value) {
            field = value
            mutableState.value = makeState()
        }

    /** 失敗的總數 */
    private var failureCount = 0L

    /** 看過通知的數量 */
    private var dismissedCount = 0L

    /** [state] 的儲存位置；初始狀態使用上面的屬性，要放在它們之後 */
    private val mutableState = MutableStateFlow(makeState())

    /** 目前的狀態 */
    val state: StateFlow<AppSessionState> = mutableState.asStateFlow()

    /** 離開的畫面有一次寫入失敗 */
    fun addLateFailure() {
        failureCount += 1
        mutableState.value = makeState()
    }

    /**
     * 處理意圖
     *
     * @param intent 使用者看過通知，其他意圖只記錄
     */
    fun send(intent: AppSessionIntent) {
        received += intent
        if (intent is AppSessionIntent.LateFailureNoticeDismissed) {
            dismissedCount = intent.shownCount
            mutableState.value = makeState()
        }
    }

    /**
     * 組出目前的狀態
     *
     * @return 全部看過時失敗總數是 0，因為測試不能設定看過的數量
     */
    private fun makeState() = AppSessionState(
        phase = phase,
        lock = AppLockState(
            isEnabled = isLocked,
            isLocked = isLocked,
            isAuthenticating = false,
            hasFailedAuthentication = false,
            isScreenLockMissing = false,
            biometryKind = BiometryKind.UNAVAILABLE,
        ),
        language = PreferredLanguage.TRADITIONAL_CHINESE,
        telemetryConsent = TelemetryConsent.DENIED,
        legacyData = LegacyDataState.ABSENT,
        lateFailureCount = if (failureCount > dismissedCount) failureCount else 0,
    )
}
