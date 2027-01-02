package com.leoho.buyledger.shared.coremodel

import com.ionspin.kotlin.bignum.decimal.BigDecimal

/**
 * 訂單中的商品項目
 *
 * @property id 商品項目的識別碼
 * @property name 商品名稱
 * @property quantity 商品數量
 * @property unitPrice 商品單價，以訂單的幣別計
 */
public data class LedgerOrderItem(
    val id: String,
    val name: String,
    val quantity: Int,
    val unitPrice: BigDecimal,
)
