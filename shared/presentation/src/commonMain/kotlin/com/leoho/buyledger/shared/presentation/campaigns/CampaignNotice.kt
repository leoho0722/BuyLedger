package com.leoho.buyledger.shared.presentation.campaigns

/** 開團清單與詳情要告知使用者的事，文字由平台產生 */
public enum class CampaignNotice {

    /** 變更狀態沒有寫入成功 */
    STATUS_CHANGE_FAILED,

    /** 收款狀態沒有寫入成功 */
    RECEIPT_CHANGE_FAILED,

    /** 訂單已在別處合併或刪除，收款狀態沒有變更 */
    RECEIPT_ORDER_CHANGED_ELSEWHERE,

    /** 結團沒有寫入成功 */
    SETTLEMENT_FAILED,

    /** 刪除沒有寫入成功 */
    DELETE_FAILED,

    /** 自動停止收單沒有寫入成功 */
    AUTO_CLOSE_FAILED,

    /** 使用者拒絕行事曆權限；可以開啟系統設定 */
    CALENDAR_ACCESS_DENIED,

    /** 裝置政策限制行事曆權限，使用者無法自行開啟 */
    CALENDAR_ACCESS_RESTRICTED,

    /** 找不到可以寫入的行事曆 */
    CALENDAR_UNAVAILABLE,

    /** 提醒事件沒有建立成功，或識別碼沒有保存成功 */
    REMINDER_CREATION_FAILED,

    /** 移除提醒時，保存的事件識別碼沒有清除成功 */
    REMINDER_LINK_REMOVAL_FAILED,

    /** 提醒已關閉，但行事曆事件沒有移除成功 */
    REMINDER_EVENT_REMOVAL_FAILED,

    /** 新的提醒已生效，但舊事件沒有移除成功 */
    OLD_REMINDER_REMOVAL_FAILED,

    /** 開團已刪除，但行事曆事件沒有移除成功 */
    REMINDER_REMOVAL_AFTER_DELETE_FAILED,
}
