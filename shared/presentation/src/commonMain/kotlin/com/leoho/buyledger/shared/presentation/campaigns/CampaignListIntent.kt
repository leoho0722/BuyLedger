package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.coremodel.CampaignStatus

/** 開團清單處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface CampaignListIntent {

    /** 畫面出現：以目前的時間重新計算 (補算還沒完成時沿用進行中的那一次)，讀取失敗過時重新讀取 */
    public data object ScreenAppeared : CampaignListIntent

    /**
     * 所在的分頁顯示或離開畫面
     *
     * 離開期間收下新的內容但不計算，回到畫面時才以最新的內容計算一次
     *
     * 建立 Store 之後，平台要對不在畫面上的分頁先送一次 `false`，沒有送之前視為在畫面上
     *
     * @property isVisible 分頁是否在畫面上
     */
    public data class TabVisibilityChanged(val isVisible: Boolean) : CampaignListIntent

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

    /**
     * 提醒的成功提示已經顯示完
     *
     * @property sequence 顯示完的提示；目前的提示已經換成新的一次時不清除
     */
    public data class ReminderFeedbackShown(val sequence: Int) : CampaignListIntent

    /** 使用者在權限被拒的說明上選擇前往系統設定 */
    public data object OpenSettingsTapped : CampaignListIntent
}

/** 開始訂閱帳本與環境事件，Store 建立後立刻送出一次 */
internal data object ListStarted : CampaignListIntent

/**
 * 讀到開團
 *
 * @property ledger 要顯示的開團與算出彙總的訂單
 */
internal data class ListLedgerReceived(val ledger: CampaignLedger) : CampaignListIntent

/** 開團從來沒有讀取成功，或無法訂閱 */
internal data object ListLoadFailed : CampaignListIntent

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
 * 開團已經不在
 *
 * @property campaignId 開團的識別碼
 * @property name 這次移除的開團名稱；別處已經先刪除時為 `null`
 * @property isEventRemoved 行事曆事件是否已移除
 */
internal data class CampaignDeletionFinished(
    val campaignId: String,
    val name: String?,
    val isEventRemoved: Boolean,
) : CampaignListIntent

/**
 * 開團沒有刪除成功
 *
 * @property campaignId 開團的識別碼
 */
internal data class CampaignDeletionFailed(val campaignId: String) : CampaignListIntent

/**
 * 行事曆提醒處理完，有要告知使用者的事
 *
 * @property notice 要告知使用者的事
 */
internal data class ReminderNoticeReceived(val notice: CampaignNotice) : CampaignListIntent

/**
 * 依使用者的要求改好了行事曆上的提醒
 *
 * @property campaignId 哪一個開團的提醒
 * @property change 完成的改變
 */
internal data class ReminderChangeReceived(val campaignId: String, val change: CampaignReminderChange) :
    CampaignListIntent

/**
 * 開團已刪除或提醒有更新的結果，之前的成功提示不再正確
 *
 * @property campaignId 提示屬於的開團
 */
internal data class ReminderFeedbackWithdrawn(val campaignId: String) : CampaignListIntent
