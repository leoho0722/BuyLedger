package com.leoho.buyledger.shared.coremodel

/** 開團是否仍在收單 */
public enum class CampaignStatus(override val rawValue: String) : RawValueEnum {

    /** 仍在收單 */
    ONGOING("ongoing"),

    /** 已停止收單 */
    CLOSED("closed"),
}
