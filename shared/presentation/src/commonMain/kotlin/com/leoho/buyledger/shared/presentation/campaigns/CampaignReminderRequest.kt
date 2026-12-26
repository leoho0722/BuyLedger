package com.leoho.buyledger.shared.presentation.campaigns

/** 開團儲存或刪除之後，交給開團清單處理的行事曆提醒要求；表單與詳情以輸出送出，清單以意圖接收 */
public sealed interface CampaignReminderRequest {

    /** 開團的識別碼 */
    public val campaignId: String

    /**
     * 開團已儲存，依表單的提醒設定建立、重建或移除行事曆事件
     *
     * @property campaignId 開團的識別碼
     * @property campaignName 儲存後的名稱
     * @property previousName 儲存前的名稱；新增時為 `null`
     * @property wantsReminder 是否要有提醒
     * @property reminderEpochMillis 提醒的時間 (Unix 毫秒)
     */
    public data class Saved(
        override val campaignId: String,
        val campaignName: String,
        val previousName: String?,
        val wantsReminder: Boolean,
        val reminderEpochMillis: Long,
    ) : CampaignReminderRequest

    /**
     * 開團已刪除，但行事曆事件沒有移除成功，需要告知使用者
     *
     * @property campaignId 已刪除的開團識別碼
     */
    public data class RemovalFailed(override val campaignId: String) : CampaignReminderRequest
}
