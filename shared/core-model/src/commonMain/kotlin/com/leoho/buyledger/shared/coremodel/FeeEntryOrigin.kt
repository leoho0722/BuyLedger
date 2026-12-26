package com.leoho.buyledger.shared.coremodel

/**
 * 訂單上一筆費用的來源
 *
 * @property storedValue 寫進資料庫與對照資料的字串
 */
public enum class FeeEntryOrigin(override val storedValue: String) : StoredValueEnum {

    /** 由訂單來源帶入 */
    ORDER_SOURCE("orderSource"),

    /** 由付款方式帶入 */
    PAYMENT_METHOD("paymentMethod"),

    /** 其他來源，不屬於訂單來源或付款方式 */
    OTHER("other"),
}
