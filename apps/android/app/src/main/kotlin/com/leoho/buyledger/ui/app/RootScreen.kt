package com.leoho.buyledger.ui.app

import com.leoho.buyledger.shared.presentation.session.AppSessionState
import com.leoho.buyledger.shared.presentation.session.LaunchPhase

/** 根畫面顯示的內容 */
sealed interface RootScreen {

    /** 還在判斷，不顯示任何內容 */
    data object Blank : RootScreen

    /** 正在更新資料或執行使用者選的處置 */
    data object Preparing : RootScreen

    /**
     * 帳本不能使用
     *
     * @property phase 原因與可以選的處置
     */
    data class LedgerUnavailable(val phase: LaunchPhase.NeedsResolution) : RootScreen

    /** 要重新開啟 App */
    data object RelaunchRequired : RootScreen

    /** 一般介面，可能被 [MainCover] 蓋住 */
    data object Tabs : RootScreen
}

/** 蓋住一般介面的畫面；蓋住時不顯示內容，但每一層的 Store 與輸入中的內容都保留 */
enum class MainCover {

    /** 鎖定畫面 */
    LOCK_SCREEN,

    /** 偏好設定恢復成預設值之後的說明 */
    SETTINGS_RESET_NOTICE,

    /** 請使用者選擇要不要收集紀錄 */
    TELEMETRY_CONSENT,
}

/**
 * 決定根畫面顯示的內容
 *
 * 帳本可以使用時 `AppCoordinator` 就建立四個根畫面的 Store，和這裡顯示哪個畫面無關；
 * 其他畫面的 Store 只在 [RootScreen.Tabs] 裡建立
 *
 * @param session App 層級的狀態
 * @return 要顯示的內容
 */
fun rootScreen(session: AppSessionState): RootScreen = when (val phase = session.phase) {
    is LaunchPhase.Preparing -> if (phase.isUpdatingData) RootScreen.Preparing else RootScreen.Blank
    is LaunchPhase.NeedsResolution -> RootScreen.LedgerUnavailable(phase)
    LaunchPhase.RelaunchRequired -> RootScreen.RelaunchRequired
    LaunchPhase.DataAvailable -> RootScreen.Tabs
}

/**
 * 決定一般介面要不要被蓋住；先解鎖，再說明設定重設，最後詢問要不要收集紀錄
 *
 * @param session App 層級的狀態
 * @param isSettingsResetNoticeNeeded 是否還沒說明偏好設定恢復成預設值
 * @return 蓋住一般介面的畫面；直接顯示內容時為 `null`
 */
fun mainCover(session: AppSessionState, isSettingsResetNoticeNeeded: Boolean): MainCover? = when {
    session.showsLockScreen -> MainCover.LOCK_SCREEN
    isSettingsResetNoticeNeeded -> MainCover.SETTINGS_RESET_NOTICE
    session.needsTelemetryConsent -> MainCover.TELEMETRY_CONSENT
    else -> null
}
