@file:UseSerializers(DecimalSerializer::class)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.domain.searchableText
import com.leoho.buyledger.shared.domain.subtotal
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

/** 訂單清單的搜尋文字與各項商品的小計 */
internal object OrderSearchSubtotalParity :
    ParitySubject<OrderSearchSubtotalParity.Input, OrderSearchSubtotalParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    /**
     * 組出訂單的搜尋文字，並算出每項商品的小計
     *
     * @param input 案例的輸入
     * @return 搜尋文字與小計，欄位見 [Expected]
     */
    override fun compute(input: Input): Expected {
        val order = input.order.toLedgerOrder()
        return Expected(searchableText = order.searchableText, subtotals = order.items.map { it.subtotal })
    }

    /**
     * 案例的輸入
     *
     * @property order 要計算的訂單
     */
    @Serializable
    class Input(val order: ParityOrder)

    /**
     * 搜尋文字與小計
     *
     * @property searchableText 訂單清單搜尋用的文字
     * @property subtotals 每項商品的小計，依商品順序，以訂單的幣別計
     */
    @Serializable
    class Expected(private val searchableText: String, private val subtotals: List<BigDecimal>)
}
