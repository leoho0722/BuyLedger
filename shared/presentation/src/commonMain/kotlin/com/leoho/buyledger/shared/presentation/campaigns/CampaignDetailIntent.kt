package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.CampaignStatus

/** 開團詳情處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface CampaignDetailIntent {

    /** 使用者在讀取失敗後重試 */
    public data object RetryRequested : CampaignDetailIntent

    /**
     * 使用者切換只看未收款
     *
     * @property isOn 是否只顯示還沒全部收款的客戶
     */
    public data class UnpaidOnlyToggled(val isOn: Boolean) : CampaignDetailIntent

    /**
     * 使用者選擇狀態
     *
     * @property status 是否仍在收單
     */
    public data class StatusSelected(val status: CampaignStatus) : CampaignDetailIntent

    /** 使用者點選結團，先詢問；已結團時忽略 */
    public data object SettleTapped : CampaignDetailIntent

    /** 使用者點選刪除，先詢問 */
    public data object DeleteTapped : CampaignDetailIntent

    /** 使用者確認結團或刪除 */
    public data object ConfirmationAccepted : CampaignDetailIntent

    /** 使用者取消結團或刪除 */
    public data object ConfirmationCancelled : CampaignDetailIntent

    /** 使用者點選編輯 */
    public data object EditTapped : CampaignDetailIntent

    /**
     * 使用者點選一筆訂單的收款狀態，改成另一個狀態；這筆訂單寫入中時忽略
     *
     * @property orderId 訂單編號
     */
    public data class ReceiptToggleTapped(val orderId: String) : CampaignDetailIntent

    /** 使用者關閉說明 */
    public data object NoticeDismissed : CampaignDetailIntent
}

/** 開始訂閱帳本與提醒，Store 建立後立刻送出一次 */
internal data object DetailStarted : CampaignDetailIntent

/**
 * 讀到開團
 *
 * @property ledger 要顯示的開團與算出結算的訂單
 */
internal data class DetailLedgerReceived(val ledger: CampaignLedger) : CampaignDetailIntent

/** 開團從來沒有讀取成功，或無法訂閱 */
internal data object DetailLoadFailed : CampaignDetailIntent

/**
 * 讀到提醒
 *
 * @property links 以開團識別碼對應的提醒
 */
internal data class DetailLinksReceived(val links: Map<String, CampaignReminderLink>) : CampaignDetailIntent

/** 提醒讀取失敗，沿用上一次的內容 */
internal data object DetailLinksFailed : CampaignDetailIntent

/**
 * 詳情內容算好
 *
 * @property content 詳情內容
 */
internal data class DetailCalculated(val content: CampaignDetailContent.Loaded) : CampaignDetailIntent

/** 詳情內容計算失敗 */
internal data object DetailCalculationFailed : CampaignDetailIntent

/** 狀態已寫入 */
internal data object DetailStatusSaved : CampaignDetailIntent

/** 狀態沒有寫入成功 */
internal data object DetailStatusFailed : CampaignDetailIntent

/**
 * 收款狀態的寫入結束
 *
 * @property orderId 訂單編號，結束後可以再次變更
 * @property notice 沒有變更時要告知的事；已變更時為 `null`
 */
internal data class DetailReceiptFinished(val orderId: String, val notice: CampaignNotice?) : CampaignDetailIntent

/** 結團已寫入 */
internal data object DetailSettlementSaved : CampaignDetailIntent

/** 結團沒有寫入成功 */
internal data object DetailSettlementFailed : CampaignDetailIntent

/**
 * 開團已經不在
 *
 * @property name 這次移除的開團名稱；別處已經先刪除時為 `null`
 * @property isEventRemoved 行事曆事件是否已移除
 */
internal data class DetailDeleted(val name: String?, val isEventRemoved: Boolean) : CampaignDetailIntent

/** 沒有移除的事件已經交給清單告知 */
internal data object DetailReminderRemovalFailureReported : CampaignDetailIntent

/** 開團沒有刪除成功 */
internal data object DetailDeletionFailed : CampaignDetailIntent
