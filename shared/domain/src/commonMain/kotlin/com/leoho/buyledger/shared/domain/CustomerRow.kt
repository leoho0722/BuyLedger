package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupNameOrdering
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.nameKey
import kotlin.time.Instant

/**
 * 客戶名單的一列
 *
 * @property name 客戶名稱
 * @property initials 顯示在頭像上的姓名縮寫
 * @property tier 客戶分級
 * @property orderCount 計入營收的訂單筆數
 * @property totalSpent 累計消費，是計入營收訂單的實際收款合計
 * @property lastOrderDate 最近一筆訂單的日期，不限計入營收的訂單
 */
public data class CustomerRow(
    val name: String,
    val initials: String,
    val tier: CustomerTier,
    val orderCount: Int,
    val totalSpent: BigDecimal,
    val lastOrderDate: Instant,
) {

    /** 把訂單彙總成客戶名單 */
    public companion object {

        /**
         * 依累計消費由高到低排列客戶，消費相同時依名稱
         *
         * 只有取消或報價中訂單的客戶也列出；縮寫與分級取自清單中的第一筆訂單
         *
         * @param orders 全部訂單，客戶名稱以 [nameKey] 相符的歸為同一位
         * @param collator 客戶名稱的排序規則
         * @return 每位客戶一列；沒有訂單時是空清單
         */
        public fun list(orders: List<LedgerOrder>, collator: NameCollator): List<CustomerRow> {
            val attributedOrders = orders.revenueAttributionOrders().groupBy { nameKey(it.customer.name) }
            return orders
                .groupBy { nameKey(it.customer.name) }
                .map { (key, customerOrders) ->
                    val customer = customerOrders.first().customer
                    val attributed = attributedOrders[key].orEmpty()
                    CustomerRow(
                        name = customer.name,
                        initials = customer.initials,
                        tier = customer.tier,
                        orderCount = attributed.size,
                        totalSpent = attributed.total { it.summary.revenue },
                        lastOrderDate = customerOrders.maxOf(LedgerOrder::date),
                    )
                }.sortedWith(
                    compareByDescending(CustomerRow::totalSpent)
                        .thenBy(LookupNameOrdering(collator), CustomerRow::name),
                )
        }
    }
}
