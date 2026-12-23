package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.domain.isCountedInCategoryBreakdown
import com.leoho.buyledger.shared.domain.merged
import com.leoho.buyledger.shared.domain.revenueAttributionOrders
import kotlin.time.Instant
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/** 計入營收與類別獲利的訂單；有合併設定時先合併其中兩張 */
internal object RevenueAttributionParity :
    ParitySubject<RevenueAttributionParity.Input, RevenueAttributionParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    override fun compute(input: Input): Expected {
        val orders = input.orders.map(ParityOrder::toLedgerOrder)
        val mergedOrder = input.merge?.mergedOrder(orders)
        val allOrders = if (mergedOrder == null) {
            orders
        } else {
            orders.map { if (it.id in mergedOrder.mergedSourceIds) it.copy(status = OrderStatus.MERGED) else it } +
                mergedOrder
        }
        return Expected(
            attributedOrderIds = allOrders.revenueAttributionOrders().map(LedgerOrder::id),
            categoryCountedOrderIds = allOrders.filter { it.isCountedInCategoryBreakdown }.map(LedgerOrder::id),
            mergedOrder = mergedOrder?.let(::ParityOrder),
        )
    }

    @Serializable
    class Input(val orders: List<ParityOrder>, val merge: Merge?)

    @Serializable
    class Merge(
        @SerialName("primaryID") private val primaryId: String,
        @SerialName("secondaryID") private val secondaryId: String,
        @SerialName("resultID") private val resultId: String,
        private val nowEpochMillis: Long,
        private val cardlessPaymentMethods: List<String>,
    ) {
        fun mergedOrder(orders: List<LedgerOrder>): LedgerOrder =
            orders.first { it.id == primaryId }
                .merged(
                    secondary = orders.first { it.id == secondaryId },
                    now = Instant.fromEpochMilliseconds(nowEpochMillis),
                    isCardless = cardlessPaymentMethods::contains,
                )
                .copy(id = resultId)
    }

    @Serializable
    class Expected(
        @SerialName("attributedOrderIDs") private val attributedOrderIds: List<String>,
        @SerialName("categoryCountedOrderIDs") private val categoryCountedOrderIds: List<String>,
        private val mergedOrder: ParityOrder?,
    )
}
