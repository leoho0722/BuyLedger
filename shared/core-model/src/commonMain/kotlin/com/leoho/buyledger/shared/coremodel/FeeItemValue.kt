package com.leoho.buyledger.shared.coremodel

import com.ionspin.kotlin.bignum.decimal.BigDecimal

/**
 * 訂單來源或付款方式替一個費用項目設定的數值
 *
 * @property feeItemName 費用項目名稱
 * @property value 比例存小數，固定金額存新台幣金額
 */
public data class FeeItemValue(
    val feeItemName: String,
    val value: BigDecimal,
)
