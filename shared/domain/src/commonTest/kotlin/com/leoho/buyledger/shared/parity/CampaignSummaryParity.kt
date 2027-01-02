@file:UseSerializers(DecimalSerializer::class)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.domain.CampaignDistributionRow
import com.leoho.buyledger.shared.domain.CampaignSummary
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

// spectra-scenario: financial-formula-parity / Name order in a fixture
// spectra-scenario: financial-formula-parity / Ordering names with numbers
// spectra-scenario: order-financial-formula / A margin that terminates within ten places
/** 一個開團的分貨與結算 */
internal object CampaignSummaryParity :
    ParitySubject<CampaignSummaryParity.Input, CampaignSummaryParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    // spectra-scenario: condition-readability / Delivery status membership is centralized
    // spectra-scenario: condition-readability / Targeted rules agree with the truth table
    // spectra-scenario: condition-readability / Targeted rules agree with the truth table / Targeted rule truth table
    /**
     * 以 [CampaignSummary.of] 彙總開團的分貨與結算
     *
     * @param input 案例的輸入
     * @return 開團彙總的各項數值，會寫成 JSON 與對照檔比對
     */
    override fun compute(input: Input): Expected {
        val orders = input.orders.map(ParityOrder::toLedgerOrder)
        val summary = CampaignSummary.of(input.campaignName, orders, parityNameCollator())
        return Expected(
            activeCount = summary.expectedArrivalCount,
            arrivedCount = summary.arrivedCount,
            deliveryRatio = summary.arrivalRatio,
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

    /**
     * 案例的輸入
     *
     * @property campaignName 開團名稱，與訂單上的開團名稱比對
     * @property orders 全部訂單，合併產生的訂單不計入開團
     */
    @Serializable
    class Input(val campaignName: String, val orders: List<ParityOrder>)

    /**
     * 分貨與結算的計算結果
     *
     * @property activeCount 未取消也未合併的訂單筆數
     * @property arrivedCount 已到貨的訂單筆數，含已交付與已取貨，不含部分到貨
     * @property deliveryRatio 到貨比例，沒有未取消也未合併的訂單時為 0
     * @property distribution 每位客戶的分貨，依客戶名稱排序
     * @property margin 毛利率，沒有收款時為 0
     * @property memberOrderIds 屬於這個開團的訂單編號，不含合併產生的訂單
     * @property outstandingAmount 未收金額
     * @property profit 毛利
     * @property receivables 應收金額
     * @property receivedAmount 已收金額
     * @property receivedRatio 已收比例，沒有應收金額時為 0
     * @property totalCost 總成本
     * @property totalItemQuantity 商品件數合計
     * @property totalRevenue 實際收款合計
     */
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

    /**
     * 開團分貨清單的一位客戶，對照檔的形式
     *
     * @property customerName 客戶名稱，不含頭尾空白
     * @property isFullyReceived 是否全部已收款
     * @property orderIds 這位客戶在這個開團的訂單編號，日期由新到舊
     * @property totalAmount 應收金額
     * @property totalQuantity 商品件數
     */
    @Serializable
    class DistributionRow(
        private val customerName: String,
        private val isFullyReceived: Boolean,
        @SerialName("orderIDs") private val orderIds: List<String>,
        private val totalAmount: BigDecimal,
        private val totalQuantity: Long,
    ) {
        /**
         * 由 [CampaignDistributionRow] 轉成對照檔的形式
         *
         * @param row 要轉換的分貨列
         */
        constructor(row: CampaignDistributionRow) : this(
            customerName = row.customerName,
            isFullyReceived = row.isFullyReceived,
            orderIds = row.orders.map(LedgerOrder::id),
            totalAmount = row.totalAmount,
            totalQuantity = row.totalQuantity,
        )
    }
}
