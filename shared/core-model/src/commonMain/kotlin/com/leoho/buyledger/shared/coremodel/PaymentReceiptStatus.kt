package com.leoho.buyledger.shared.coremodel

/** 訂單的收款進度 */
public enum class PaymentReceiptStatus(override val rawValue: String) : RawValueEnum {

    /** 尚未收款 */
    PENDING("pending"),

    /** 已收款 */
    RECEIVED("received"),
}
