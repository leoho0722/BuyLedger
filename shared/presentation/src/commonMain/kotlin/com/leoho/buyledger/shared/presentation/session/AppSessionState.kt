package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.BiometryKind
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LaunchResolutionOption
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import com.leoho.buyledger.shared.capabilities.TelemetryConsent

/**
 * 整個 App 一份的啟動、鎖定、介面語言、收集紀錄的同意與通知狀態，所有視窗共用
 *
 * 啟動階段和鎖定互相獨立：鎖定只蓋住畫面，不影響啟動階段
 *
 * @property phase 啟動階段；只有 [LaunchPhase.DataAvailable] 時可以建立讀寫帳本的 Store
 * @property lock App 鎖定的狀態
 * @property language 使用者選用的介面語言；資料可用之前的畫面也使用它
 * @property telemetryConsent 使用者是否同意收集使用情形、當機與執行速度的紀錄
 * @property legacyData 舊版資料的狀態；資料可用之前是 `null`
 * @property lateFailureCount 畫面關閉後才失敗、需要告知使用者的寫入總數
 * @property dismissedLateFailureCount 其中使用者已經看過通知的數量
 * @property pendingUnlock 解鎖成功後才執行的事
 */
@ConsistentCopyVisibility
public data class AppSessionState internal constructor(
    val phase: LaunchPhase,
    val lock: AppLockState,
    val language: PreferredLanguage,
    val telemetryConsent: TelemetryConsent,
    val legacyData: LegacyDataState?,
    val lateFailureCount: Long,
    internal val dismissedLateFailureCount: Long,
    internal val pendingUnlock: PendingUnlock?,
) {

    /**
     * 建立沒有進行中工作的狀態，供平台的預覽與測試使用
     *
     * @param phase 啟動階段
     * @param lock App 鎖定的狀態
     * @param language 使用者選用的介面語言
     * @param telemetryConsent 使用者是否同意收集紀錄
     * @param legacyData 舊版資料的狀態
     * @param lateFailureCount 需要告知使用者的失敗寫入總數
     */
    public constructor(
        phase: LaunchPhase,
        lock: AppLockState,
        language: PreferredLanguage,
        telemetryConsent: TelemetryConsent,
        legacyData: LegacyDataState?,
        lateFailureCount: Long,
    ) : this(
        phase,
        lock,
        language,
        telemetryConsent,
        legacyData,
        lateFailureCount,
        dismissedLateFailureCount = 0,
        pendingUnlock = null,
    )

    /** 鎖定畫面是否要蓋住目前的畫面；不能顯示主內容時，只蓋說明了帳本內容的畫面 */
    public val showsLockScreen: Boolean
        get() = lock.isLocked && when (val current = phase) {
            LaunchPhase.DataAvailable -> true
            is LaunchPhase.NeedsResolution -> current.details.hidesContentWhileLocked
            is LaunchPhase.Preparing, LaunchPhase.RelaunchRequired -> false
        }

    /** 是否要先請使用者選擇要不要收集紀錄，選了才顯示主內容；資料還不能使用或鎖住時先不問 */
    public val needsTelemetryConsent: Boolean
        get() = phase == LaunchPhase.DataAvailable && !lock.isLocked && telemetryConsent == TelemetryConsent.UNDECIDED

    /** 現在是否要告知離開的畫面有操作沒有完成；主內容看不到時先不告知 */
    public val showsLateFailureNotice: Boolean
        get() = phase == LaunchPhase.DataAvailable && !lock.isLocked && lateFailureCount > dismissedLateFailureCount
}

/**
 * App 鎖定的狀態
 *
 * @property isEnabled 使用者是否啟用 App 鎖定
 * @property isLocked 內容是否鎖住
 * @property isAuthenticating 是否正在等解鎖驗證的結果
 * @property hasFailedAuthentication 上一次解鎖驗證是否沒有通過
 * @property isScreenLockMissing 沒有通過是不是因為裝置沒有設定螢幕鎖定，要先設定才能解鎖
 * @property biometryKind 裝置支援的生物辨識種類，回到前景時重新讀取
 */
public data class AppLockState(
    val isEnabled: Boolean,
    val isLocked: Boolean,
    val isAuthenticating: Boolean,
    val hasFailedAuthentication: Boolean,
    val isScreenLockMissing: Boolean,
    val biometryKind: BiometryKind,
)

/** 啟動階段 */
public sealed interface LaunchPhase {

    /**
     * 準備中
     *
     * @property isUpdatingData 是否要顯示準備畫面；`false` 代表還在判斷，不必顯示任何內容
     */
    public data class Preparing(val isUpdatingData: Boolean) : LaunchPhase

    /**
     * 不能顯示主內容，由使用者決定怎麼處理
     *
     * @property details 平台給的處置與原因
     * @property confirmation 等使用者再確認一次的處置；沒有時為 `null`
     * @property hasFailedUnlock 上一次需要解鎖的動作是否因為驗證沒有通過而沒執行
     * @property resolvingCode 正在執行的處置代碼；沒有在執行時為 `null`
     * @property isMigrationStatusPresented 是否開著資料遷移狀態頁
     */
    public data class NeedsResolution(
        val details: LaunchReadiness.NeedsResolution,
        val confirmation: LaunchResolutionOption? = null,
        val hasFailedUnlock: Boolean = false,
        val resolvingCode: String? = null,
        val isMigrationStatusPresented: Boolean = false,
    ) : LaunchPhase

    /** 關閉 App 再開啟後才能使用；這個行程不會再離開這個階段 */
    public data object RelaunchRequired : LaunchPhase

    /** 資料可以使用 */
    public data object DataAvailable : LaunchPhase
}

/** 解鎖成功後才執行的事 */
internal sealed interface PendingUnlock {

    /**
     * 執行一個處置
     *
     * @property code 處置代碼
     * @property explanation 使用者做選擇時的原因說明字串；解鎖後原因不同就不執行
     */
    data class Resolution(val code: String, val explanation: String) : PendingUnlock

    /** 開啟資料遷移狀態頁 */
    data object MigrationStatus : PendingUnlock
}
