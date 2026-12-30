package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupNameOrdering
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace

/**
 * 一個開團的分貨與結算
 *
 * @property memberOrders 屬於這個開團的訂單，不含合併產生的訂單
 * @property distribution 每位客戶的分貨，依客戶名稱排序
 */
public data class CampaignSummary(
    val memberOrders: List<LedgerOrder>,
    val distribution: List<CampaignDistributionRow>,
) {

    /** [memberOrders] 各自的收款、成本與獲利，順序相同 */
    private val summaries = memberOrders.map { it.summary }

    /** 訂單筆數 */
    val orderCount: Int = memberOrders.size

    /** 商品件數 */
    val totalItemQuantity: Long = memberOrders.sumOf { it.itemQuantity }

    /** 應收金額 */
    val receivables: BigDecimal = memberOrders.total(LedgerOrder::chargedAmount)

    /** 已收金額 */
    val receivedAmount: BigDecimal = memberOrders.filter { it.isPaymentReceived }.total(LedgerOrder::chargedAmount)

    /** 未收金額 */
    val outstandingAmount: BigDecimal = receivables - receivedAmount

    /** 已收比例，只用於進度條長度；沒有應收金額時為 0 */
    val receivedRatio: Double = displayRatio(receivedAmount, receivables)

    /** 總成本 */
    val totalCost: BigDecimal = summaries.total(OrderSummary::totalCost)

    /** 實際收款合計 */
    val totalRevenue: BigDecimal = summaries.total(OrderSummary::revenue)

    /** 毛利 */
    val profit: BigDecimal = summaries.total(OrderSummary::profit)

    /** 毛利率；沒有收款時為 0 */
    val margin: BigDecimal = margin(profit, totalRevenue)

    /** 已到貨的訂單筆數，含已交付與已取貨，不含部分到貨 */
    val arrivedCount: Int = memberOrders.count { it.status in OrderStatus.arrivedStatuses }

    /** 未取消也未合併的訂單筆數 */
    val expectedArrivalCount: Int =
        memberOrders.count { it.status != OrderStatus.CANCELLED && it.status != OrderStatus.MERGED }

    /** 到貨比例，[arrivedCount] 除以 [expectedArrivalCount]，只用於進度條長度；[expectedArrivalCount] 為 0 時為 0 */
    val arrivalRatio: Double = if (expectedArrivalCount == 0) 0.0 else arrivedCount.toDouble() / expectedArrivalCount

    /** 還沒全部收款的客戶 */
    val unpaidDistribution: List<CampaignDistributionRow>
        get() = distribution.filterNot { it.isFullyReceived }

    /** 建立開團彙總 */
    public companion object {

        /**
         * 彙總開團 [campaignName]
         *
         * @param campaignName 開團名稱，以 [nameKey] 比對訂單上的開團名稱
         * @param orders 全部訂單；合併產生的訂單不計入，其餘不分狀態都計入
         * @param collator 客戶名稱的排序規則
         * @return 這個開團的彙總；沒有訂單時成員與分貨都是空清單
         */
        public fun of(
            campaignName: String,
            orders: List<LedgerOrder>,
            collator: NameCollator,
        ): CampaignSummary {
            val key = nameKey(campaignName)
            val members = orders.filter { order ->
                !order.isMergeResult && order.campaignNames.any { nameKey(it) == key }
            }
            return of(members, collator)
        }

        /**
         * 一次彙總多個開團，只掃描一次 [orders]
         *
         * @param campaignNames 開團名稱，以 [nameKey] 比對訂單上的開團名稱
         * @param orders 全部訂單；合併產生的訂單不計入，其餘不分狀態都計入
         * @param collator 客戶名稱的排序規則
         * @return [campaignNames] 的每個名稱對應的彙總，沒有訂單的開團也有一筆
         */
        public fun batch(
            campaignNames: List<String>,
            orders: List<LedgerOrder>,
            collator: NameCollator,
        ): Map<String, CampaignSummary> {
            val membersByKey = campaignNames.associate { nameKey(it) to mutableListOf<LedgerOrder>() }
            for (order in orders) {
                if (order.isMergeResult) continue
                for (name in order.campaignNames) membersByKey[nameKey(name)]?.add(order)
            }
            val summariesByKey = membersByKey.mapValues { (_, members) -> of(members, collator) }
            return campaignNames.associateWith { summariesByKey.getValue(nameKey(it)) }
        }

        /**
         * 以已篩出的成員訂單建立彙總，客戶名稱去掉頭尾空白後分組
         *
         * @param members 屬於同一個開團的訂單
         * @param collator 客戶名稱的排序規則
         * @return 彙總，分貨依客戶名稱排序
         */
        private fun of(members: List<LedgerOrder>, collator: NameCollator): CampaignSummary {
            val distribution = members
                .groupBy { nameKey(it.customer.name.trimmedWhitespace()) }
                .values
                .map { customerOrders ->
                    CampaignDistributionRow(
                        customerName = customerOrders
                            .first()
                            .customer.name
                            .trimmedWhitespace(),
                        orders = customerOrders.sortedWith(LedgerReadOrder),
                    )
                }.sortedWith(compareBy(LookupNameOrdering(collator)) { it.customerName })
            return CampaignSummary(memberOrders = members, distribution = distribution)
        }
    }
}

/**
 * 開團分貨清單的一位客戶
 *
 * @property customerName 客戶名稱，不含頭尾空白
 * @property orders 這位客戶在這個開團的訂單，日期由新到舊
 */
public data class CampaignDistributionRow(val customerName: String, val orders: List<LedgerOrder>) {

    /** 商品件數 */
    val totalQuantity: Long = orders.sumOf { it.itemQuantity }

    /** 應收金額 */
    val totalAmount: BigDecimal = orders.total(LedgerOrder::chargedAmount)

    /** 是否全部已收款 */
    val isFullyReceived: Boolean = orders.all { it.isPaymentReceived }
}

/** 訂單的商品件數合計，以 [Long] 相加避免溢位 */
private val LedgerOrder.itemQuantity: Long
    get() = items.sumOf { it.quantity.toLong() }

/** 訂單是否已收款 */
private val LedgerOrder.isPaymentReceived: Boolean
    get() = paymentReceiptStatus == PaymentReceiptStatus.RECEIVED
