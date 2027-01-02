package com.leoho.buyledger.shared.data

/** 帳本的紀錄種類，依寫入的順序排列 */
public enum class DatasetEntity {

    /** 商品類別 */
    CATEGORY,

    /** 付款方式 */
    PAYMENT_METHOD,

    /** 訂單來源 */
    ORDER_SOURCE,

    /** 對帳狀態 */
    RECONCILIATION_STATUS,

    /** 費用項目 */
    FEE_ITEM,

    /** 開團 */
    CAMPAIGN,

    /** 開團的行事曆提醒 */
    CAMPAIGN_REMINDER_LINK,

    /** 訂單 */
    ORDER,
}
