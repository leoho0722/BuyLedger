package com.leoho.buyledger.shared.coremodel

/**
 * 開團是否仍在收單
 *
 * @property storedValue 寫進資料庫與對照資料的字串
 */
public enum class CampaignStatus(override val storedValue: String) : StoredValueEnum {

    /** 仍在收單 */
    ONGOING("ongoing"),

    /** 已停止收單 */
    CLOSED("closed"),
}
