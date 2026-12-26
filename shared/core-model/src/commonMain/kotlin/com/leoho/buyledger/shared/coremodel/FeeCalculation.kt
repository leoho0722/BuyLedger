package com.leoho.buyledger.shared.coremodel

/**
 * 費用項目的計算方式
 *
 * @property storedValue 寫進資料庫與對照資料的字串
 */
public enum class FeeCalculation(override val storedValue: String) : StoredValueEnum {

    /** 固定金額，數值以新台幣計 */
    FIXED_AMOUNT("fixedAmount"),

    /** 比例，數值乘上比例基準 */
    RATE("rate"),
}
