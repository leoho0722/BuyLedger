package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo

/** 商品類別的數量，每個類別一筆訂單 */
private const val CATEGORY_COUNT = 300

/** 付款方式的數量 */
private const val PAYMENT_METHOD_COUNT = 30

/** 歸屬進行中開團的訂單數量 */
private const val ASSIGNED_ORDER_COUNT = 5

/** 訂單日期分布的天數 */
private const val DAY_SPAN = 28

/**
 * 大量分類情境的主檔、開團與訂單
 *
 * 只有前 5 筆訂單歸屬進行中的開團，所以「類別 001」至「類別 005」屬於開團中，其餘 295 個屬於已收單
 *
 * @property values 組裝訂單的欄位與日期
 */
internal class SeedLargeCategoryFilter(private val values: SeedOrderValues) {

    /**
     * 組出這個情境的全部內容
     *
     * @return 含 300 個商品類別與 30 種付款方式的主檔、1 個開團與 300 筆訂單
     */
    fun seed(): LedgerSeed {
        val categories = List(CATEGORY_COUNT) { "類別 ${(it + 1).toString().padStart(length = 3, padChar = '0')}" }
        val paymentMethods = List(PAYMENT_METHOD_COUNT) {
            PaymentMethodInfo(
                name = "付款方式 ${(it + 1).toString().padStart(length = 2, padChar = '0')}",
                flags = SeedLookups.plainFlags,
            )
        }
        val campaign = Campaign(
            id = "UITEST-CFL-CMP",
            name = "分類驗收大量進行中團",
            openDate = values.daysBefore(20),
            closeDate = values.daysBefore(-15),
            status = CampaignStatus.ONGOING,
            settledDate = null,
            notes = "",
        )
        val orders = categories.mapIndexed { index, category ->
            values
                .makeOrder(
                    id = seedId("UITEST-CFL", index + 1),
                    customer = values.makeCustomer("大量驗收客", "CL"),
                    status = OrderStatus.CONFIRMED,
                    date = values.daysBefore(index % DAY_SPAN + 1),
                    item = values.makeItem(10_001 + index, category, unitPrice = 1_000),
                    itemCost = 1_000,
                    chargedAmount = 1_500,
                ).copy(
                    categories = listOf(category),
                    paymentMethod = paymentMethods[index % paymentMethods.size].name,
                    campaignNames = if (index < ASSIGNED_ORDER_COUNT) listOf(campaign.name) else emptyList(),
                )
        }
        return LedgerSeed(SeedLookups.of(categories, paymentMethods), listOf(campaign), orders)
    }
}
