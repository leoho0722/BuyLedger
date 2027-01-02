package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.OrderStatus
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant

/** 分類篩選的兩個種子組合的測試；iOS 與 Android 的 UI 測試依這些內容判斷篩選的結果 */
class LedgerSeedCategoryFilterTest {

    /** 測試使用的基準時間 */
    private val referenceTime = Instant.parse("2026-04-30T15:30:00Z")

    /** 驗證一般情境的商品類別分成進行中與已收單兩群，長名稱只在已收單 */
    @Test
    fun makeLedgerSeed_一般情境_類別依開團分成兩群() {
        // When
        val seed = makeLedgerSeed(SeedProfile.CATEGORY_FILTER, referenceTime)

        // Then
        val ongoing = seed.ongoingCategories()
        assertEquals(setOf("美妝", "3C", "零食"), ongoing)
        assertEquals(
            setOf("服飾", "精品", "生活雜貨", "書籍", "aespa Lemonade QQ 音樂限定禮包"),
            seed.lookups.categories.toSet() - ongoing,
        )
    }

    /** 驗證一般情境的訂單都已確認，當月以信用卡購買美妝或書籍的只有四筆 */
    @Test
    fun makeLedgerSeed_一般情境_當月信用卡的美妝與書籍有四筆() {
        // When
        val orders = makeLedgerSeed(SeedProfile.CATEGORY_FILTER, referenceTime).orders

        // Then
        val matchingIds = orders
            .filter { it.date.toString().startsWith("2026-04") && it.paymentMethod == "信用卡" }
            .filter { order -> order.categories.any { it == "美妝" || it == "書籍" } }
            .sortedByDescending { it.date }
            .map { it.id }
        assertEquals(setOf(OrderStatus.CONFIRMED), orders.map { it.status }.toSet())
        assertEquals(listOf("UITEST-CF-001", "UITEST-CF-004", "UITEST-CF-007", "UITEST-CF-010"), matchingIds)
    }

    /** 驗證大量情境有 30 種付款方式，進行中的只有前五個商品類別 */
    @Test
    fun makeLedgerSeed_大量情境_前五個類別進行中() {
        // When
        val seed = makeLedgerSeed(SeedProfile.CATEGORY_FILTER_LARGE, referenceTime)

        // Then
        assertEquals(30, seed.lookups.paymentMethods.size)
        assertEquals((1..5).map { "類別 00$it" }.toSet(), seed.ongoingCategories())
    }

    /**
     * 進行中開團的訂單使用的商品類別
     *
     * @return 類別名稱
     */
    private fun LedgerSeed.ongoingCategories(): Set<String> {
        val ongoingNames = campaigns
            .filter { it.status == CampaignStatus.ONGOING && (it.closeDate == null || it.closeDate!! > referenceTime) }
            .map { it.name }
            .toSet()
        return orders
            .filter { order -> order.campaignNames.any(ongoingNames::contains) }
            .flatMap { it.categories }
            .toSet()
    }
}
