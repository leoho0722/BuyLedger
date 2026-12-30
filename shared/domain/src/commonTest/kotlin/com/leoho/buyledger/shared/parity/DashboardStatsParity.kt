@file:UseSerializers(DecimalSerializer::class)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.domain.DashboardStats
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers
import kotlin.time.Instant

// spectra-scenario: financial-formula-parity / A growth rate without a previous value
// spectra-scenario: financial-formula-parity / Removing the Swift dashboard statistics
/** 總覽頁的本月統計與走勢 */
internal object DashboardStatsParity :
    ParitySubject<DashboardStatsParity.Input, DashboardStatsParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    /**
     * 以 [DashboardStats.calculate] 計算總覽頁的本月統計與走勢
     *
     * @param input 案例的輸入
     * @return 總覽統計的計算結果
     */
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
            costDelta = stats.costGrowth,
            goalPercent = stats.goalPercent,
            goalProgress = stats.goalProgress,
            margin = stats.margin,
            marginDelta = stats.marginDelta,
            orderCount = stats.orderCount,
            profit = stats.profit,
            profitDelta = stats.profitGrowth,
            recentOrderIds = stats.recentOrders.map(LedgerOrder::id),
            revenue = stats.revenue,
            revenueDelta = stats.revenueGrowth,
            sparkline = stats.sparkline,
        )
    }

    /**
     * 案例的輸入
     *
     * @property firstWeekday 一週的第一天，1 是週日，2 是週一；統計計算不讀取，只傳給 `LedgerCalendar`
     * @property monthlyGoal 月目標金額，0 表示未設定
     * @property nowEpochMillis 目前時間，Unix 紀元起算的毫秒數，所在的月份是本月
     * @property orders 全部訂單
     * @property timeZone 劃分月份的時區名稱
     */
    @Serializable
    class Input(
        val firstWeekday: Int,
        val monthlyGoal: BigDecimal,
        val nowEpochMillis: Long,
        val orders: List<ParityOrder>,
        val timeZone: String,
    )

    /**
     * 總覽統計的計算結果
     *
     * @property activeCount 進行中的訂單筆數，不限本月
     * @property cost 本月成本
     * @property costDelta 成本相對上月的成長率，上月為 0 時為 `null`
     * @property goalPercent 達成月目標的整數百分比，0 到 100，小數捨去，未設定目標時為 0
     * @property goalProgress 達成月目標的比例，0 到 1
     * @property margin 本月毛利率，沒有營業額時為 0
     * @property marginDelta 毛利率減去上月的毛利率，上月沒有計入營收的訂單時為 `null`
     * @property orderCount 本月計入營收的訂單筆數
     * @property profit 本月淨獲利
     * @property profitDelta 淨獲利相對上月的成長率，上月為 0 時為 `null`
     * @property recentOrderIds 最近的訂單編號，由新到舊，最多 4 筆
     * @property revenue 本月營業額
     * @property revenueDelta 營業額相對上月的成長率，上月為 0 時為 `null`
     * @property sparkline 近 12 個月的淨獲利，由舊到新
     */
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
