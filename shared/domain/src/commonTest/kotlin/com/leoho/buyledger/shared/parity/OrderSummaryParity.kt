@file:UseSerializers(DecimalSerializer::class)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.domain.OrderSummary
import com.leoho.buyledger.shared.domain.applyingPaymentMethodFlags
import com.leoho.buyledger.shared.domain.merged
import com.leoho.buyledger.shared.domain.summary
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

/** 訂單的收款、成本與獲利；有第二張訂單時先合併，有付款方式分類時再套用 */
internal object OrderSummaryParity :
    ParitySubject<OrderSummaryParity.Input, OrderSummaryParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    override fun compute(input: Input): Expected {
        var order = input.order.toLedgerOrder()
        input.mergingOrder?.let { mergingOrder ->
            order = order.merged(mergingOrder.toLedgerOrder(), now = order.date, isCardless = { false })
        }
        input.paymentMethodFlags?.let { flags ->
            order = order.applyingPaymentMethodFlags(flags.toPaymentMethodFlags())
        }
        val summary = order.summary
        return Expected(
            cardlessDeductionAmount = order.cardlessDeductionAmount,
            cardlessSupplementAmount = order.cardlessSupplementAmount,
            costLines = summary.costLines(parityNameCollator()).map(::ParityCostLine),
            fees = summary.fees,
            margin = summary.margin,
            profit = summary.profit,
            revenue = summary.revenue,
            shippingCost = summary.shippingCost,
            totalCost = summary.totalCost,
        )
    }

    @Serializable
    class Input(
        val order: ParityOrder,
        val mergingOrder: ParityOrder?,
        val paymentMethodFlags: ParityPaymentMethodFlags?,
    )

    @Serializable
    class Expected(
        private val cardlessDeductionAmount: BigDecimal,
        private val cardlessSupplementAmount: BigDecimal,
        private val costLines: List<ParityCostLine>,
        private val fees: BigDecimal,
        private val margin: BigDecimal,
        private val profit: BigDecimal,
        private val revenue: BigDecimal,
        private val shippingCost: BigDecimal,
        private val totalCost: BigDecimal,
    )
}

/** 成本明細的一項在對照檔的形式 */
@Serializable
internal class ParityCostLine(private val id: String, private val amount: BigDecimal) {

    constructor(line: OrderSummary.CostLine) : this(id = line.kind.identifier, amount = line.amount)
}
