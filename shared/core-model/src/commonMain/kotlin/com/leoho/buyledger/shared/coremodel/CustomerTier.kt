package com.leoho.buyledger.shared.coremodel

/** 客戶的分級 */
public enum class CustomerTier(override val rawValue: String) : RawValueEnum {

    /** 新客戶 */
    NEW("new"),

    /** 一般客戶 */
    REGULAR("regular"),

    /** 高價值或高頻客戶 */
    VIP("vip"),
}
