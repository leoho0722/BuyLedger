@file:UseSerializers(CustomerTierSerializer::class, DecimalSerializer::class)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.domain.CustomerRow
import com.leoho.buyledger.shared.domain.CustomerRows
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

// spectra-scenario: financial-formula-parity / Two customers with equal totals
/** 客戶名單 */
internal object CustomerRowsParity :
    ParitySubject<CustomerRowsParity.Input, CustomerRowsParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    override fun compute(input: Input): Expected {
        val orders = input.orders.map(ParityOrder::toLedgerOrder)
        return Expected(CustomerRows.build(orders, parityNameCollator()).map(::Row))
    }

    @Serializable
    class Input(val orders: List<ParityOrder>)

    @Serializable
    class Expected(private val rows: List<Row>)

    @Serializable
    class Row(
        private val initials: String,
        private val lastOrderDateEpochMillis: Long,
        private val name: String,
        private val orderCount: Int,
        private val tier: CustomerTier,
        private val totalSpent: BigDecimal,
    ) {
        constructor(row: CustomerRow) : this(
            initials = row.initials,
            lastOrderDateEpochMillis = row.lastOrderDate.toEpochMilliseconds(),
            name = row.name,
            orderCount = row.orderCount,
            tier = row.tier,
            totalSpent = row.totalSpent,
        )
    }
}
