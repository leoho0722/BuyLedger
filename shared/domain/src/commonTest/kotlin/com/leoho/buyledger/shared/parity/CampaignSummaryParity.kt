@file:UseSerializers(DecimalSerializer::class)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.domain.CampaignDistributionRow
import com.leoho.buyledger.shared.domain.CampaignSummary
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

// spectra-scenario: financial-formula-parity / Ordering names with numbers
/** 一個開團的分貨與結算 */
internal object CampaignSummaryParity :
    ParitySubject<CampaignSummaryParity.Input, CampaignSummaryParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    override fun compute(input: Input): Expected {
        val orders = input.orders.map(ParityOrder::toLedgerOrder)
        val summary = CampaignSummary.of(input.campaignName, orders, parityNameCollator())
        return Expected(
            activeCount = summary.activeCount,
            arrivedCount = summary.arrivedCount,
            deliveryRatio = summary.deliveryRatio,
            distribution = summary.distribution.map(::DistributionRow),
            margin = summary.margin,
            memberOrderIds = summary.memberOrders.map(LedgerOrder::id),
            outstandingAmount = summary.outstandingAmount,
            profit = summary.profit,
            receivables = summary.receivables,
            receivedAmount = summary.receivedAmount,
            receivedRatio = summary.receivedRatio,
            totalCost = summary.totalCost,
            totalItemQuantity = summary.totalItemQuantity,
            totalRevenue = summary.totalRevenue,
        )
    }

    @Serializable
    class Input(val campaignName: String, val orders: List<ParityOrder>)

    @Serializable
    class Expected(
        private val activeCount: Int,
        private val arrivedCount: Int,
        private val deliveryRatio: Double,
        private val distribution: List<DistributionRow>,
        private val margin: BigDecimal,
        @SerialName("memberOrderIDs") private val memberOrderIds: List<String>,
        private val outstandingAmount: BigDecimal,
        private val profit: BigDecimal,
        private val receivables: BigDecimal,
        private val receivedAmount: BigDecimal,
        private val receivedRatio: Double,
        private val totalCost: BigDecimal,
        private val totalItemQuantity: Long,
        private val totalRevenue: BigDecimal,
    )

    @Serializable
    class DistributionRow(
        private val customerName: String,
        private val isFullyReceived: Boolean,
        @SerialName("orderIDs") private val orderIds: List<String>,
        private val totalAmount: BigDecimal,
        private val totalQuantity: Long,
    ) {
        constructor(row: CampaignDistributionRow) : this(
            customerName = row.customerName,
            isFullyReceived = row.isFullyReceived,
            orderIds = row.orders.map(LedgerOrder::id),
            totalAmount = row.totalAmount,
            totalQuantity = row.totalQuantity,
        )
    }
}
