package com.leoho.buyledger.shared.coremodel

/**
 * 訂單的收款進度
 *
 * @property storedValue 寫進資料庫與對照資料的字串
 */
public enum class PaymentReceiptStatus(override val storedValue: String) : StoredValueEnum {

    /** 尚未收款 */
    PENDING("pending"),

    /** 已收款 */
    RECEIVED("received"),
}
