package com.leoho.buyledger.shared.coremodel

/**
 * 訂單中的客戶資料
 *
 * @property name 客戶名稱，也是彙總客戶的依據
 * @property initials 顯示在頭像上的姓名縮寫
 * @property tier 客戶分級
 */
public data class LedgerCustomer(
    val name: String,
    val initials: String,
    val tier: CustomerTier,
)
