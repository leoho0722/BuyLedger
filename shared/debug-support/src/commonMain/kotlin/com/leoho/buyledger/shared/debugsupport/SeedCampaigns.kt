package com.leoho.buyledger.shared.debugsupport

import com.ionspin.kotlin.bignum.decimal.toBigDecimal
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus

/**
 * 開團與營收歸屬情境的開團、訂單與歸屬關係
 *
 * @property values 組裝訂單的欄位與日期
 */
internal class SeedCampaigns(private val values: SeedOrderValues) {

    /**
     * 兩個開團、歸屬它們的兩筆來源訂單，以及沒有歸團的合併結果
     *
     * 合併結果的金額與運費是兩筆來源逐欄相加，和實際合併的結果相同
     *
     * @return 主檔、2 個開團與 3 筆訂單
     */
    fun revenueAttribution(): LedgerSeed {
        val beauty = makeOpenEndedCampaign(id = "UITEST-REV-CAM-001", name = "營收驗收美妝團")
        val clothing = makeOpenEndedCampaign(id = "UITEST-REV-CAM-002", name = "營收驗收服飾團")
        val firstSource = values
            .makeOrder(
                id = "UITEST-REV-001",
                customer = values.makeCustomer("營收驗收甲", "RA"),
                status = OrderStatus.DELIVERED,
                date = values.daysBefore(1),
                item = values.makeItem(701, "營收驗收美妝品", unitPrice = 6_000),
                itemCost = 6_000,
                chargedAmount = 10_000,
            ).copy(campaignNames = listOf(beauty.name))
        val secondSource = values
            .makeOrder(
                id = "UITEST-REV-002",
                customer = values.makeCustomer("營收驗收乙", "RB"),
                status = OrderStatus.DELIVERED,
                date = values.daysBefore(2),
                item = values.makeItem(702, "營收驗收服飾品", unitPrice = 5_000),
                itemCost = 5_000,
                chargedAmount = 8_000,
            ).copy(categories = listOf("服飾"), campaignNames = listOf(clothing.name))
        val mergeResult = values
            .makeOrder(
                id = "UITEST-REV-RESULT",
                customer = values.makeCustomer("營收驗收合併", "RC"),
                status = OrderStatus.DELIVERED,
                date = values.daysBefore(0),
                item = values.makeItem(703, "營收驗收合併品", unitPrice = 11_000),
                itemCost = 11_000,
                chargedAmount = 18_000,
            ).copy(
                orderSource = "官方網站",
                categories = emptyList(),
                domesticShipping = 120.toBigDecimal(),
                internationalShipping = 560.toBigDecimal(),
                mergedSourceIds = listOf(firstSource.id, secondSource.id),
            )
        return LedgerSeed(
            lookups = SeedLookups.basic(),
            campaigns = listOf(beauty, clothing),
            orders = listOf(firstSource, secondSource, mergeResult)
                .map { it.copy(paymentReceiptStatus = PaymentReceiptStatus.RECEIVED) },
        )
    }

    /**
     * 進行中與已結團各一個，8 筆訂單中有 4 筆歸屬它們
     *
     * @return 主檔、2 個開團與 8 筆訂單
     */
    fun campaignsWithOrders(): LedgerSeed {
        val ongoing = Campaign(
            id = "CMP-SAMPLE-KR-APR",
            name = "四月韓國團",
            openDate = values.daysBefore(20),
            closeDate = values.daysBefore(-7),
            status = CampaignStatus.ONGOING,
            settledDate = null,
            notes = "美妝與服飾為主，集運倉收滿即出。",
        )
        val closed = Campaign(
            id = "CMP-SAMPLE-JP-MAR",
            name = "三月日本團",
            openDate = values.daysBefore(60),
            closeDate = values.daysBefore(45),
            status = CampaignStatus.CLOSED,
            settledDate = values.daysBefore(25),
            notes = "",
        )
        val orders = SeedSampleOrders(values).fullOrders()
        val assigned = listOf(
            orders[0].assigned(ongoing, PaymentReceiptStatus.RECEIVED, daysBefore = 4),
            orders[1].assigned(ongoing, PaymentReceiptStatus.PENDING, daysBefore = 6),
            orders[2].assigned(closed, PaymentReceiptStatus.RECEIVED, daysBefore = 50),
            orders[3].assigned(ongoing, PaymentReceiptStatus.RECEIVED, daysBefore = 9),
        )
        return LedgerSeed(
            lookups = SeedLookups.basic(),
            campaigns = listOf(ongoing, closed),
            orders = assigned + orders.drop(assigned.size),
        )
    }

    /**
     * 建立 10 天前開始、沒有截止日的進行中開團
     *
     * @param id 開團的識別碼
     * @param name 開團的名稱
     * @return 開團
     */
    private fun makeOpenEndedCampaign(id: String, name: String) = Campaign(
        id = id,
        name = name,
        openDate = values.daysBefore(10),
        closeDate = null,
        status = CampaignStatus.ONGOING,
        settledDate = null,
        notes = "",
    )

    /**
     * 把訂單歸屬到開團
     *
     * @param campaign 歸屬的開團
     * @param receiptStatus 收款狀態
     * @param daysBefore 改寫後的訂單日期在基準時間的幾天前
     * @return 改寫後的訂單
     */
    private fun LedgerOrder.assigned(
        campaign: Campaign,
        receiptStatus: PaymentReceiptStatus,
        daysBefore: Int,
    ): LedgerOrder = copy(
        date = values.daysBefore(daysBefore),
        campaignNames = listOf(campaign.name),
        paymentReceiptStatus = receiptStatus,
    )
}
