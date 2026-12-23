@file:UseSerializers(DecimalSerializer::class)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.domain.DashboardStats
import kotlin.time.Instant
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

/** 總覽頁的本月統計與走勢 */
internal object DashboardStatsParity :
    ParitySubject<DashboardStatsParity.Input, DashboardStatsParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    override fun compute(input: Input): Expected {
        val stats = DashboardStats.calculate(
            orders = input.orders.map(ParityOrder::toLedgerOrder),
            monthlyGoal = input.monthlyGoal,
            now = Instant.fromEpochMilliseconds(input.nowEpochMillis),
            calendar = parityCalendar(input.timeZone, input.firstWeekday),
        )
        return Expected(
            activeCount = stats.activeCount,
            cost = stats.cost,
            costDelta = stats.costDelta,
            goalPercent = stats.goalPercent,
            goalProgress = stats.goalProgress,
            margin = stats.margin,
            marginDelta = stats.marginDelta,
            orderCount = stats.orderCount,
            profit = stats.profit,
            profitDelta = stats.profitDelta,
            recentOrderIds = stats.recentOrders.map(LedgerOrder::id),
            revenue = stats.revenue,
            revenueDelta = stats.revenueDelta,
            sparkline = stats.sparkline,
        )
    }

    @Serializable
    class Input(
        val firstWeekday: Int,
        val monthlyGoal: BigDecimal,
        val nowEpochMillis: Long,
        val orders: List<ParityOrder>,
        val timeZone: String,
    )

    @Serializable
    class Expected(
        private val activeCount: Int,
        private val cost: BigDecimal,
        private val costDelta: BigDecimal?,
        private val goalPercent: Int,
        private val goalProgress: Double,
        private val margin: BigDecimal,
        private val marginDelta: BigDecimal?,
        private val orderCount: Int,
        private val profit: BigDecimal,
        private val profitDelta: BigDecimal?,
        @SerialName("recentOrderIDs") private val recentOrderIds: List<String>,
        private val revenue: BigDecimal,
        private val revenueDelta: BigDecimal?,
        private val sparkline: List<Double>,
    )
}
