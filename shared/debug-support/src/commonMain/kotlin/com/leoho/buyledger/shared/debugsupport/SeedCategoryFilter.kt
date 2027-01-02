package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus

/** 名稱最長的商品類別，用來確認選項不會被截斷 */
private const val LONG_CATEGORY = "aespa Lemonade QQ 音樂限定禮包"

/**
 * 一般分類篩選情境的商品類別、開團與訂單
 *
 * 以 2026-04-30 UTC 為基準時間，新增類別的「3C」與「零食」屬於開團中，「書籍」與 [LONG_CATEGORY] 屬於已收單
 *
 * 不限條件是 10 筆；本月、信用卡、類別為美妝或書籍的是 `UITEST-CF-001`、`004`、`007` 與 `010`
 *
 * @property values 組裝訂單的欄位與日期
 */
internal class SeedCategoryFilter(private val values: SeedOrderValues) {

    /** 進行中的開團甲 */
    private val ongoingA = Campaign(
        id = "UITEST-CF-CMP-A",
        name = "分類驗收進行中甲",
        openDate = values.daysBefore(20),
        closeDate = values.daysBefore(-15),
        status = CampaignStatus.ONGOING,
        settledDate = null,
        notes = "",
    )

    /** 進行中的開團乙 */
    private val ongoingB = Campaign(
        id = "UITEST-CF-CMP-B",
        name = "分類驗收進行中乙",
        openDate = values.daysBefore(12),
        closeDate = values.daysBefore(-5),
        status = CampaignStatus.ONGOING,
        settledDate = null,
        notes = "",
    )

    /** 已收單的開團丙 */
    private val closed = Campaign(
        id = "UITEST-CF-CMP-C",
        name = "分類驗收已收團丙",
        openDate = values.daysBefore(30),
        closeDate = values.daysBefore(20),
        status = CampaignStatus.CLOSED,
        settledDate = values.daysBefore(5),
        notes = "",
    )

    /**
     * 組出這個情境的全部內容
     *
     * @return 含 8 個商品類別的主檔、3 個開團與 10 筆訂單
     */
    fun seed(): LedgerSeed = LedgerSeed(
        lookups = SeedLookups.basic(additionalCategories = listOf("3C", "零食", "書籍", LONG_CATEGORY)),
        campaigns = listOf(ongoingA, ongoingB, closed),
        orders = listOf(
            makeOrder(1, "美妝", daysBefore = 2, campaign = ongoingA),
            makeOrder(2, "3C", daysBefore = 3, campaign = ongoingA),
            makeOrder(3, "美妝", daysBefore = 4, campaign = ongoingB).copy(paymentMethod = "銀行轉帳"),
            makeOrder(4, "書籍", daysBefore = 5, campaign = closed),
            makeOrder(5, LONG_CATEGORY, daysBefore = 6, campaign = closed),
            makeOrder(6, "美妝", daysBefore = 40, campaign = ongoingA),
            makeOrder(7, "美妝", daysBefore = 10, campaign = null),
            makeOrder(8, "零食", daysBefore = 8, campaign = ongoingB),
            makeOrder(9, "書籍", daysBefore = 9, campaign = closed).copy(paymentMethod = "無卡"),
            makeOrder(10, "美妝", daysBefore = 12, campaign = ongoingB),
        ),
    )

    /**
     * 建立一筆使用信用卡的訂單，商品名稱和商品類別相同
     *
     * @param number 訂單的順序，從 1 開始
     * @param category 商品類別
     * @param daysBefore 訂單日期在基準時間的幾天前
     * @param campaign 歸屬的開團；沒有歸團時為 `null`
     * @return 訂單
     */
    private fun makeOrder(
        number: Int,
        category: String,
        daysBefore: Int,
        campaign: Campaign?,
    ): LedgerOrder = values
        .makeOrder(
            id = seedId("UITEST-CF", number),
            customer = values.makeCustomer("分類驗收客", "CF"),
            status = OrderStatus.CONFIRMED,
            date = values.daysBefore(daysBefore),
            item = values.makeItem(9_000 + number, category, unitPrice = 1_000),
            itemCost = 1_000,
            chargedAmount = 1_500,
        ).copy(categories = listOf(category), campaignNames = listOfNotNull(campaign?.name))
}
