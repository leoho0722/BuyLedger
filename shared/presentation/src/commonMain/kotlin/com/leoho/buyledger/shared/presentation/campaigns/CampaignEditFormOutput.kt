package com.leoho.buyledger.shared.presentation.campaigns

/** 開團表單交給父層處理的事 */
public sealed interface CampaignEditFormOutput {

    /**
     * 開團改了名稱，訂單上的名稱已一併更新；依名稱篩選訂單的畫面要跟著換
     *
     * @property previousName 改名前的名稱
     * @property name 改名後的名稱
     */
    public data class CampaignRenamed(val previousName: String, val name: String) : CampaignEditFormOutput

    /**
     * 儲存後要處理行事曆提醒
     *
     * @property request 交給開團清單的提醒要求
     */
    public data class ReminderRequested(val request: CampaignReminderRequest) : CampaignEditFormOutput

    /** 開團已儲存，可以關閉表單 */
    public data object Saved : CampaignEditFormOutput

    /** 使用者放棄或沒有修改就離開，可以關閉表單 */
    public data object CloseRequested : CampaignEditFormOutput
}
