package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus

/** 分析區間情境的月數，每個月一筆訂單 */
private const val INSIGHTS_MONTH_COUNT = 12

/**
 * 客戶排行與分析區間情境的訂單
 *
 * @property values 組裝訂單的欄位與日期
 */
internal class SeedAnalytics(private val values: SeedOrderValues) {

    /**
     * 4 位客戶、金額高低差明顯的 5 筆訂單，第一位客戶有兩筆
     *
     * @return 5 筆訂單
     */
    fun customerRankingOrders(): List<LedgerOrder> {
        val firstCustomer = values.makeCustomer("林書宇", "SY", CustomerTier.VIP)
        return listOf(
            makeRankingOrder(1, firstCustomer, daysBefore = 2, charged = 60_000, cost = 36_000),
            makeRankingOrder(2, firstCustomer, daysBefore = 5, charged = 20_000, cost = 12_000),
            makeRankingOrder(3, values.makeCustomer("Mika 周", "MZ"), daysBefore = 3, charged = 45_000, cost = 27_000),
            makeRankingOrder(4, values.makeCustomer("Ariel 陳", "AC"), daysBefore = 4, charged = 24_000, cost = 14_000),
            makeRankingOrder(
                5,
                values.makeCustomer("Iris 楊", "IY", CustomerTier.NEW),
                daysBefore = 6,
                charged = 12_000,
                cost = 7_000,
            ),
        )
    }

    /**
     * 自基準時間往前 12 個月每月一筆，金額逐月遞減，輪流使用各個訂單來源與商品類別
     *
     * @return 12 筆訂單，由新到舊
     */
    fun insightsRangeOrders(): List<LedgerOrder> = List(INSIGHTS_MONTH_COUNT) { offset ->
        val cost = 18_000 - offset * 1_200
        val sources = SeedLookups.orderSourceNames
        val categories = SeedLookups.basicCategories
        values
            .makeOrder(
                id = seedId("UITEST-INS", offset + 1),
                customer = values.makeCustomer("Vivi 王", "VW"),
                status = OrderStatus.DELIVERED,
                date = values.monthsBefore(offset),
                item = values.makeItem(500 + offset, "月度代購商品 ${offset + 1}", unitPrice = cost),
                itemCost = cost,
                chargedAmount = 30_000 - offset * 2_000,
            ).copy(
                orderSource = sources[offset % sources.size],
                categories = listOf(categories[offset % categories.size]),
            )
    }

    /**
     * 建立客戶排行的一筆訂單
     *
     * @param number 訂單的順序，從 1 開始
     * @param customer 客戶
     * @param daysBefore 訂單日期在基準時間的幾天前
     * @param charged 收款金額
     * @param cost 商品成本
     * @return 訂單
     */
    private fun makeRankingOrder(
        number: Int,
        customer: LedgerCustomer,
        daysBefore: Int,
        charged: Int,
        cost: Int,
    ): LedgerOrder = values.makeOrder(
        id = seedId("UITEST-RNK", number),
        customer = customer,
        status = OrderStatus.DELIVERED,
        date = values.daysBefore(daysBefore),
        item = values.makeItem(399 + number, "代購商品 $number", unitPrice = cost),
        itemCost = cost,
        chargedAmount = charged,
    )
}

/**
 * 組出帶三位數編號的識別碼
 *
 * @param prefix 編號之前的文字
 * @param number 編號
 * @return 例如 `UITEST-INS-001`
 */
internal fun seedId(prefix: String, number: Int): String =
    "$prefix-${number.toString().padStart(length = 3, padChar = '0')}"
