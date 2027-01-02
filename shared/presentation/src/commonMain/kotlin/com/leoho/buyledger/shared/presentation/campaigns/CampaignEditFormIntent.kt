package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus

/** 開團表單處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface CampaignEditFormIntent {

    /**
     * 使用者修改名稱
     *
     * @property name 目前的輸入
     */
    public data class NameChanged(val name: String) : CampaignEditFormIntent

    /**
     * 使用者選擇開團日期
     *
     * @property epochMillis 開團日期 (Unix 毫秒)
     */
    public data class OpenDateChanged(val epochMillis: Long) : CampaignEditFormIntent

    /**
     * 使用者選擇結單日期
     *
     * @property epochMillis 結單日期 (Unix 毫秒)
     */
    public data class CloseDateChanged(val epochMillis: Long) : CampaignEditFormIntent

    /**
     * 使用者選擇狀態
     *
     * @property status 是否仍在收單
     */
    public data class StatusSelected(val status: CampaignStatus) : CampaignEditFormIntent

    /**
     * 使用者修改備註
     *
     * @property notes 目前的輸入
     */
    public data class NotesChanged(val notes: String) : CampaignEditFormIntent

    /**
     * 使用者切換訂購提醒
     *
     * @property isEnabled 是否要提醒
     */
    public data class ReminderToggled(val isEnabled: Boolean) : CampaignEditFormIntent

    /**
     * 使用者選擇提醒時間
     *
     * @property epochMillis 提醒的時間 (Unix 毫秒)
     */
    public data class ReminderTimeChanged(val epochMillis: Long) : CampaignEditFormIntent

    /** 使用者點選儲存 */
    public data object SaveTapped : CampaignEditFormIntent

    /** 使用者要關閉表單；有修改時先詢問，儲存中忽略 */
    public data object CloseRequested : CampaignEditFormIntent

    /** 使用者確認捨棄修改 */
    public data object DiscardConfirmed : CampaignEditFormIntent

    /** 使用者選擇繼續編輯 */
    public data object DiscardCancelled : CampaignEditFormIntent

    /** 開團在別處改過之後，使用者放棄目前的輸入改載入最新內容 */
    public data object LatestContentRequested : CampaignEditFormIntent

    /** 使用者在讀取失敗後重試 */
    public data object RetryRequested : CampaignEditFormIntent
}

/** 編輯時開始讀取開團，Store 建立後立刻送出一次 */
internal data object FormStarted : CampaignEditFormIntent

/**
 * 讀到要編輯的開團
 *
 * @property campaign 讀到的開團，儲存時的比對基底
 * @property draft 依它與目前的提醒建立的表單內容
 * @property hasReminder 這個開團是否有提醒
 */
internal data class FormLoaded(
    val campaign: Campaign,
    val draft: CampaignDraft,
    val hasReminder: Boolean,
) : CampaignEditFormIntent

/** 第一次讀取開團失敗 */
internal data object FormLoadFailed : CampaignEditFormIntent

/** 第一次讀取時開團已經不存在 */
internal data object FormCampaignMissing : CampaignEditFormIntent

/** 載入最新內容失敗 */
internal data object FormReloadFailed : CampaignEditFormIntent

/** 載入最新內容時開團已經不存在 */
internal data object FormReloadedMissing : CampaignEditFormIntent

/**
 * 開團已寫入
 *
 * @property campaign 寫入的開團
 * @property previousName 寫入前的名稱；新增時為 `null`
 */
internal data class FormSaveSucceeded(val campaign: Campaign, val previousName: String?) : CampaignEditFormIntent

/** 名稱和其他開團重複，沒有寫入 */
internal data object FormNameRejected : CampaignEditFormIntent

/** 寫入失敗 */
internal data object FormSaveFailed : CampaignEditFormIntent

/**
 * 開團在別處改過或刪除，沒有寫入
 *
 * @property isRemoved 是否已經刪除
 */
internal data class FormSaveConflicted(val isRemoved: Boolean) : CampaignEditFormIntent
