package com.leoho.buyledger.shared.presentation.campaigns

/**
 * 開團已儲存，依表單的提醒設定建立、重建或移除行事曆事件
 *
 * @property campaignId 開團的識別碼
 * @property campaignName 儲存後的名稱
 * @property previousName 儲存前的名稱；新增時為 `null`
 * @property wantsReminder 是否要有提醒
 * @property reminderEpochMillis 提醒的時間 (Unix 毫秒)
 */
internal data class CampaignReminderRequest(
    val campaignId: String,
    val campaignName: String,
    val previousName: String?,
    val wantsReminder: Boolean,
    val reminderEpochMillis: Long,
) {

    /** 沒有處理成功時要告知使用者的事 */
    val failureNotice: CampaignNotice
        get() = if (wantsReminder) {
            CampaignNotice.REMINDER_CREATION_FAILED
        } else {
            CampaignNotice.REMINDER_LINK_REMOVAL_FAILED
        }
}
