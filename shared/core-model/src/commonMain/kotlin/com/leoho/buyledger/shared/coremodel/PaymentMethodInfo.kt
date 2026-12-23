package com.leoho.buyledger.shared.coremodel

/**
 * 付款方式主檔的一筆
 *
 * @property name 付款方式名稱
 * @property flags 付款方式的分類
 */
public data class PaymentMethodInfo(
    val name: String,
    val flags: PaymentMethodFlags,
)

/**
 * 付款方式的分類，決定訂單的哪些欄位有效，不從名稱判斷
 *
 * @property isCardless 是否為無卡付款
 * @property isBankTransfer 是否為銀行匯款
 */
public data class PaymentMethodFlags(
    val isCardless: Boolean,
    val isBankTransfer: Boolean,
)
