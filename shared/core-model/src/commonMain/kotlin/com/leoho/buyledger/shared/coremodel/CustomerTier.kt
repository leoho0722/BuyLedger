package com.leoho.buyledger.shared.coremodel

/**
 * 客戶的分級
 *
 * @property storedValue 寫進資料庫與對照資料的字串
 */
public enum class CustomerTier(override val storedValue: String) : StoredValueEnum {

    /** 新客戶 */
    NEW("new"),

    /** 一般客戶 */
    REGULAR("regular"),

    /** 高價值或高頻客戶 */
    VIP("vip"),
}
