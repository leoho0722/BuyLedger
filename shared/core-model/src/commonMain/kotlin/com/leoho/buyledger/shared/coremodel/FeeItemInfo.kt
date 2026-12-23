package com.leoho.buyledger.shared.coremodel

import com.ionspin.kotlin.bignum.decimal.BigDecimal

/**
 * 費用項目主檔的一筆
 *
 * @property name 費用項目名稱
 * @property calculation 計算方式
 * @property rateBase 比例基準；固定金額時不使用
 * @property rounding 尾數處理方式
 * @property defaultValue 預設值；比例存小數，固定金額存新台幣金額
 * @property appliesToNewOrders 新訂單是否自動帶入
 */
public data class FeeItemInfo(
    val name: String,
    val calculation: FeeCalculation,
    val rateBase: FeeRateBase,
    val rounding: FeeRounding,
    val defaultValue: BigDecimal,
    val appliesToNewOrders: Boolean,
)
