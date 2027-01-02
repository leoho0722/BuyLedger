package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem

/** 這項商品的小計，單價乘以數量，以訂單的幣別計，不捨入 */
public val LedgerOrderItem.subtotal: BigDecimal
    get() = unitPrice * BigDecimal.fromInt(quantity)
