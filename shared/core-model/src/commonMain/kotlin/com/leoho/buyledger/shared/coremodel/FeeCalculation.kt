package com.leoho.buyledger.shared.coremodel

/** 費用項目的計算方式 */
public enum class FeeCalculation(override val rawValue: String) : RawValueEnum {

    /** 固定金額，數值以新台幣計 */
    FIXED_AMOUNT("fixedAmount"),

    /** 比例，數值乘上比例基準 */
    RATE("rate"),
}
