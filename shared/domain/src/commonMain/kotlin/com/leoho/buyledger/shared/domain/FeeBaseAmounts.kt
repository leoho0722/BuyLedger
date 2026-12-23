package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.LedgerOrder

/**
 * 比例費用的兩種計算基準
 *
 * @property foreignCardPayment 國外刷卡支付金額，是商品成本加上來源國的當地運費
 * @property chargedAmount 收款金額，不受無卡補款與折抵影響
 */
public data class FeeBaseAmounts(
    val foreignCardPayment: BigDecimal,
    val chargedAmount: BigDecimal,
) {

    /** [rateBase] 對應的基準金額 */
    public fun amount(rateBase: FeeRateBase): BigDecimal = when (rateBase) {
        FeeRateBase.FOREIGN_CARD_PAYMENT -> foreignCardPayment
        FeeRateBase.CHARGED_AMOUNT -> chargedAmount
    }
}

/** 計算這張訂單的費用時使用的基準金額 */
public val LedgerOrder.feeBaseAmounts: FeeBaseAmounts
    get() = FeeBaseAmounts(
        foreignCardPayment = itemCost + foreignDomesticShipping,
        chargedAmount = chargedAmount,
    )
