package com.leoho.buyledger.shared.domain

/**
 * 只有名稱、沒有附帶設定的主檔，改名時只需要換掉名稱與訂單的引用
 *
 * 訂單來源、付款方式與費用項目改名時會連同設定一起寫入，各有自己的操作
 *
 * @property lookupKind 對應的主檔種類
 */
public enum class LookupManagedKind(public val lookupKind: LookupKind) {

    /** 商品類別 */
    CATEGORY(LookupKind.CATEGORY),

    /** 對帳狀態 */
    RECONCILIATION_STATUS(LookupKind.RECONCILIATION_STATUS),
}
