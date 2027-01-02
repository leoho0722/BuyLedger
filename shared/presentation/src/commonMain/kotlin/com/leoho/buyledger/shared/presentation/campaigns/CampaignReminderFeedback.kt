package com.leoho.buyledger.shared.presentation.campaigns

/** 依使用者的要求，對行事曆上的訂購提醒完成的改變 */
public enum class CampaignReminderChange {

    /** 加入新的提醒 */
    ADDED,

    /** 以新的名稱或時間取代原本的提醒 */
    UPDATED,

    /** 移除提醒 */
    REMOVED,
}

/**
 * 提醒改好之後短暫顯示的成功提示，不需要使用者處理
 *
 * @property sequence 這個清單的第幾次提示；連續兩次的種類相同時，平台依它分辨是新的一次
 * @property change 完成的改變
 */
public data class CampaignReminderFeedback(val sequence: Int, val change: CampaignReminderChange)
