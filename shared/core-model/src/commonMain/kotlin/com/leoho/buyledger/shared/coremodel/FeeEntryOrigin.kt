package com.leoho.buyledger.shared.coremodel

/** 訂單上一筆費用的來源 */
public enum class FeeEntryOrigin(override val rawValue: String) : RawValueEnum {

    /** 由訂單來源帶入 */
    ORDER_SOURCE("orderSource"),

    /** 由付款方式帶入 */
    PAYMENT_METHOD("paymentMethod"),

    /** 其他來源，不屬於訂單來源或付款方式 */
    OTHER("other"),
}
