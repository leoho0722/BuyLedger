package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.CalendarAccess
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.CampaignStatus

/** 開團清單處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface CampaignListIntent {

    /** 畫面出現：以目前的時間重新計算，讀取失敗過時重新讀取 */
    public data object ScreenAppeared : CampaignListIntent

    /** 使用者在讀取失敗後重試 */
    public data object RetryRequested : CampaignListIntent

    /**
     * 使用者選擇狀態篩選
     *
     * @property status 只顯示這個狀態；`null` 時全部顯示
     */
    public data class StatusFilterSelected(val status: CampaignStatus?) : CampaignListIntent

    /**
     * 使用者選擇分組單位
     *
     * @property grouping 分組的單位
     */
    public data class GroupingSelected(val grouping: CampaignGrouping) : CampaignListIntent

    /** 使用者點選新增開團 */
    public data object CreateTapped : CampaignListIntent

    /**
     * 使用者要編輯一個開團
     *
     * @property campaignId 開團的識別碼
     */
    public data class EditRequested(val campaignId: String) : CampaignListIntent

    /**
     * 使用者點選一個開團
     *
     * @property campaignId 開團的識別碼
     */
    public data class CampaignSelected(val campaignId: String) : CampaignListIntent

    /**
     * 使用者要刪除一個開團，先詢問
     *
     * @property campaignId 開團的識別碼
     */
    public data class DeleteRequested(val campaignId: String) : CampaignListIntent

    /** 使用者確認刪除 */
    public data object DeleteConfirmed : CampaignListIntent

    /** 使用者取消刪除 */
    public data object DeleteCancelled : CampaignListIntent

    /** 使用者關閉說明 */
    public data object NoticeDismissed : CampaignListIntent

    /** 使用者在權限被拒的說明上選擇前往系統設定 */
    public data object OpenSettingsTapped : CampaignListIntent

    /**
     * 表單或詳情要求處理行事曆提醒
     *
     * @property request 提醒要求
     */
    public data class ReminderRequested(val request: CampaignReminderRequest) : CampaignListIntent
}

/** 開始訂閱帳本、提醒與環境事件，Store 建立後立刻送出一次 */
internal data object ListStarted : CampaignListIntent

/**
 * 讀到開團
 *
 * @property ledger 要顯示的開團與算出彙總的訂單
 */
internal data class ListLedgerReceived(val ledger: CampaignLedger) : CampaignListIntent

/** 開團從來沒有讀取成功，或無法訂閱 */
internal data object ListLoadFailed : CampaignListIntent

/**
 * 讀到提醒
 *
 * @property links 以開團識別碼對應的提醒
 */
internal data class ReminderLinksReceived(val links: Map<String, CampaignReminderLink>) : CampaignListIntent

/** 提醒讀取失敗，沿用上一次的內容 */
internal data object ReminderLinksFailed : CampaignListIntent

/** 回到前景或裝置時間大幅改變 */
internal data object ListEnvironmentChanged : CampaignListIntent

/**
 * 清單內容算好
 *
 * @property content 清單內容
 * @property calendarSettings 計算採用的曆法設定
 */
internal data class ListCalculated(
    val content: CampaignListContent.Loaded,
    val calendarSettings: LedgerCalendarSettings,
) : CampaignListIntent

/** 清單內容計算失敗 */
internal data object ListCalculationFailed : CampaignListIntent

/** 自動停止收單結束 */
internal data object AutoCloseFinished : CampaignListIntent

/** 自動停止收單沒有寫入成功 */
internal data object AutoCloseFailed : CampaignListIntent

/**
 * 開團已刪除
 *
 * @property campaignId 開團的識別碼
 * @property name 開團名稱
 * @property isEventRemoved 行事曆事件是否已移除
 */
internal data class CampaignRemovalFinished(val campaignId: String, val name: String, val isEventRemoved: Boolean) :
    CampaignListIntent

/**
 * 開團沒有刪除成功
 *
 * @property campaignId 開團的識別碼
 */
internal data class CampaignRemovalFailed(val campaignId: String) : CampaignListIntent

/**
 * 行事曆權限詢問完成
 *
 * @property request 要建立提醒的開團
 * @property access 詢問之後的權限
 */
internal data class ReminderAccessResolved(
    val request: CampaignReminderRequest.Saved,
    val access: CalendarAccess,
) : CampaignListIntent

/**
 * 一個開團的提醒處理完
 *
 * @property campaignId 開團的識別碼
 * @property link 新保存的提醒；沒有建立時為 `null`
 * @property isLinkRemoved 保存的提醒是否已清除
 * @property notice 要告知使用者的事；沒有時為 `null`
 */
internal data class ReminderFinished(
    val campaignId: String,
    val link: CampaignReminderLink? = null,
    val isLinkRemoved: Boolean = false,
    val notice: CampaignNotice? = null,
) : CampaignListIntent
