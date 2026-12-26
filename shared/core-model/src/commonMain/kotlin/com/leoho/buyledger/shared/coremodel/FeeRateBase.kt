package com.leoho.buyledger.shared.coremodel

/**
 * 比例費用乘上的金額
 *
 * @property storedValue 寫進資料庫與對照資料的字串
 */
public enum class FeeRateBase(override val storedValue: String) : StoredValueEnum {

    /** 國外刷卡支付金額，即商品成本加上來源國當地運費 */
    FOREIGN_CARD_PAYMENT("foreignCardPayment"),

    /** 收款金額，不受無卡補款或折抵影響 */
    CHARGED_AMOUNT("chargedAmount"),
}
