package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.BiometryKind
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import com.leoho.buyledger.shared.capabilities.TelemetryConsent

/** 整個 App 所在的場景階段，由平台彙整所有視窗後回報 */
public enum class SessionScenePhase {

    /** 在前景並可以操作 */
    ACTIVE,

    /** 暫時不能操作，例如系統對話框蓋住 */
    INACTIVE,

    /** 在背景 */
    BACKGROUND,
}

/** [AppSessionState] 處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface AppSessionIntent {

    /**
     * 場景階段改變；建立 Store 後要送一次目前的階段
     *
     * @property phase 目前的階段
     */
    public data class ScenePhaseChanged(val phase: SessionScenePhase) : AppSessionIntent

    /** 使用者在鎖定畫面要求解鎖 */
    public data object UnlockRequested : AppSessionIntent

    /**
     * 使用者在同意頁選擇要不要收集紀錄；已經選過時不處理
     *
     * @property isAllowed 是否同意
     */
    public data class TelemetryConsentChosen(val isAllowed: Boolean) : AppSessionIntent

    /**
     * 使用者選了一個處置
     *
     * @property code 處置代碼
     */
    public data class ResolutionSelected(val code: String) : AppSessionIntent

    /** 使用者在確認訊息同意執行處置 */
    public data object ResolutionConfirmed : AppSessionIntent

    /** 使用者關閉確認訊息 */
    public data object ConfirmationCancelled : AppSessionIntent

    /** 使用者要開啟資料遷移狀態頁 */
    public data object MigrationStatusRequested : AppSessionIntent

    /** 使用者關閉資料遷移狀態頁 */
    public data object MigrationStatusClosed : AppSessionIntent

    /**
     * 使用者看過寫入沒有儲存的通知
     *
     * @property shownCount 顯示通知時的 [AppSessionState.lateFailureCount]；之後才發生的失敗仍會再告知
     */
    public data class LateFailureNoticeDismissed(val shownCount: Long) : AppSessionIntent
}

/** 開始訂閱啟動準備、保存的設定與失敗寫入次數，Store 建立後立刻送出一次 */
internal data object Started : AppSessionIntent

/**
 * 平台送出啟動準備的結果，或使用者選的處置做完時平台目前的結果
 *
 * @property readiness 目前的結果
 */
internal data class ReadinessReceived(val readiness: LaunchReadiness) : AppSessionIntent

/**
 * 保存的 App 鎖定設定改變
 *
 * @property isEnabled 是否啟用
 */
internal data class ProtectionChanged(val isEnabled: Boolean) : AppSessionIntent

/**
 * 保存的介面語言改變
 *
 * @property language 使用者選用的語言
 */
internal data class LanguageChanged(val language: PreferredLanguage) : AppSessionIntent

/**
 * 保存的收集紀錄選擇改變，或同意頁的選擇已經保存
 *
 * @property consent 保存的選擇
 */
internal data class TelemetryConsentChanged(val consent: TelemetryConsent) : AppSessionIntent

/** 同意頁的選擇沒有保存，要再問一次 */
internal data object TelemetryConsentSaveFailed : AppSessionIntent

/**
 * 需要告知使用者的失敗寫入總數改變
 *
 * @property count 目前的總數
 */
internal data class LateFailureCountChanged(val count: Long) : AppSessionIntent

/**
 * 解鎖驗證結束
 *
 * @property result 驗證結果
 */
internal data class UnlockFinished(val result: AuthenticationResult) : AppSessionIntent

/**
 * 讀到裝置支援的生物辨識種類
 *
 * @property kind 生物辨識種類
 */
internal data class BiometryKindRead(val kind: BiometryKind) : AppSessionIntent

/** 使用者選的處置沒有做完就丟出錯誤 */
internal data object ResolutionFailed : AppSessionIntent
