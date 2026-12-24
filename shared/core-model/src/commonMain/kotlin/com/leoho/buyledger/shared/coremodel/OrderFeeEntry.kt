package com.leoho.buyledger.shared.coremodel

import com.ionspin.kotlin.bignum.decimal.BigDecimal

/**
 * 訂單上的一筆費用，保存帶入當下的完整設定，計算時不再讀取主檔
 *
 * @property name 費用名稱
 * @property calculation 計算方式
 * @property rateBase 比例基準；固定金額時不使用
 * @property rounding 尾數處理方式
 * @property value 比例存小數 (5% 是 0.05)，固定金額存新台幣金額
 * @property origin 費用來源
 */
public data class OrderFeeEntry(
    val name: String,
    val calculation: FeeCalculation,
    val rateBase: FeeRateBase,
    val rounding: FeeRounding,
    val value: BigDecimal,
    val origin: FeeEntryOrigin,
) {

    /**
     * 以費用項目主檔的設定建立一筆費用
     *
     * @param feeItem 提供名稱、計算方式、比例基準與尾數處理方式的費用項目
     * @param value 新訂單帶入時傳 [FeeItemInfo.defaultValue]，由訂單來源或付款方式帶入時傳設定的數值
     * @param origin 費用來源
     */
    public constructor(feeItem: FeeItemInfo, value: BigDecimal, origin: FeeEntryOrigin) : this(
        name = feeItem.name,
        calculation = feeItem.calculation,
        rateBase = feeItem.rateBase,
        rounding = feeItem.rounding,
        value = value,
        origin = origin,
    )
}
