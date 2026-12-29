package com.leoho.buyledger.shared.debugsupport

import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import kotlin.time.Instant

/** 每個種子組合的內容的測試 */
class LedgerSeedTest {

    /** 測試使用的基準時間，不是零時才看得出日期有沒有取整天 */
    private val referenceTime = Instant.parse("2026-04-30T15:30:00Z")

    /** 驗證每個種子組合的商品類別、開團與訂單筆數 */
    @Test
    fun makeLedgerSeed_每個組合_筆數和列出的相同() {
        // Given
        val expected = mapOf(
            SeedProfile.EMPTY to Triple(0, 0, 0),
            SeedProfile.LOOKUPS_ONLY to Triple(4, 0, 0),
            SeedProfile.MINIMAL_ORDERS to Triple(4, 0, 3),
            SeedProfile.FULL_ORDERS to Triple(4, 0, 8),
            SeedProfile.PAYMENT_METHOD_CORRECTION to Triple(4, 0, 1),
            SeedProfile.REVENUE_ATTRIBUTION to Triple(4, 2, 3),
            SeedProfile.CAMPAIGNS_WITH_ORDERS to Triple(4, 2, 8),
            SeedProfile.MERGE_CANDIDATES to Triple(4, 0, 3),
            SeedProfile.MERGE_PHOTOS to Triple(4, 0, 2),
            SeedProfile.PHOTOS to Triple(4, 0, 1),
            SeedProfile.CUSTOMER_RANKING to Triple(4, 0, 5),
            SeedProfile.INSIGHTS_RANGE to Triple(4, 0, 12),
            SeedProfile.CATEGORY_FILTER to Triple(8, 3, 10),
            SeedProfile.CATEGORY_FILTER_LARGE to Triple(300, 1, 300),
        )

        // When
        val actual = SeedProfile.entries.associateWith { profile ->
            val seed = makeLedgerSeed(profile, referenceTime)
            Triple(seed.lookups.categories.size, seed.campaigns.size, seed.orders.size)
        }

        // Then
        assertEquals(expected, actual)
    }

    /** 驗證訂單引用的類別、來源、付款方式與開團都在同一個種子裡，編號也不重複 */
    @Test
    fun makeLedgerSeed_每個組合_訂單引用的名稱都存在() {
        for (profile in SeedProfile.entries) {
            // When
            val seed = makeLedgerSeed(profile, referenceTime)

            // Then
            val categories = seed.orders.flatMap { it.categories }.toSet()
            val sources = seed.orders.map { it.orderSource }.toSet()
            // 報價中的訂單還沒有付款方式
            val paymentMethods = seed.orders
                .map { it.paymentMethod }
                .filter { it.isNotEmpty() }
                .toSet()
            val campaigns = seed.orders.flatMap { it.campaignNames }.toSet()
            assertTrue(seed.lookups.categories.containsAll(categories), "$profile 的商品類別")
            assertTrue(
                seed.lookups.orderSources
                    .map { it.name }
                    .containsAll(sources),
                "$profile 的訂單來源",
            )
            assertTrue(
                seed.lookups.paymentMethods
                    .map { it.name }
                    .containsAll(paymentMethods),
                "$profile 的付款方式",
            )
            assertTrue(seed.campaigns.map { it.name }.containsAll(campaigns), "$profile 的開團")
            assertEquals(
                seed.orders.size,
                seed.orders
                    .map { it.id }
                    .toSet()
                    .size,
                "$profile 的訂單編號",
            )
        }
    }

    /** 驗證訂單日期是 UTC 的零時，依天數往前推 */
    @Test
    fun makeLedgerSeed_少量訂單_日期是UTC零時() {
        // When
        val dates = makeLedgerSeed(SeedProfile.MINIMAL_ORDERS, referenceTime).orders.map { it.date.toString() }

        // Then
        assertEquals(listOf("2026-04-30T00:00:00Z", "2026-04-29T00:00:00Z", "2026-04-23T00:00:00Z"), dates)
    }

    /** 驗證分析區間的訂單每月一筆，當月沒有同一天時是月底 */
    @Test
    fun makeLedgerSeed_分析區間_每月一筆且沒有同一天時是月底() {
        // When
        val dates = makeLedgerSeed(SeedProfile.INSIGHTS_RANGE, referenceTime).orders.map { it.date.toString() }

        // Then
        assertEquals("2026-04-30T00:00:00Z", dates.first())
        assertEquals("2026-02-28T00:00:00Z", dates[2])
        assertEquals("2025-05-30T00:00:00Z", dates.last())
    }

    /** 驗證合併照片情境的 2 筆訂單各有 3 張內容不同的照片，合計超過一筆訂單的上限 */
    @Test
    fun makeLedgerSeed_合併照片_兩筆合計六張不同的照片() {
        // When
        val seed = makeLedgerSeed(SeedProfile.MERGE_PHOTOS, referenceTime)

        // Then
        val photos = seed.orders.map { seed.photosByOrderId.getValue(it.id) }
        assertEquals(listOf(3, 3), photos.map { it.size })
        assertEquals(
            6,
            photos
                .flatten()
                .map { it.toList() }
                .toSet()
                .size,
        )
    }

    /** 驗證照片情境的 5 張照片都是 JPEG，而且內容各不相同 */
    @Test
    fun makeLedgerSeed_照片_五張不同的JPEG() {
        // When
        val seed = makeLedgerSeed(SeedProfile.PHOTOS, referenceTime)

        // Then
        val photos = seed.photosByOrderId.getValue(seed.orders.single().id)
        assertEquals(5, photos.map { it.toList() }.toSet().size)
        for (photo in photos) {
            assertContentEquals(byteArrayOf(0xFF.toByte(), 0xD8.toByte()), photo.copyOfRange(0, 2))
            assertContentEquals(
                byteArrayOf(0xFF.toByte(), 0xD9.toByte()),
                photo.copyOfRange(photo.size - 2, photo.size),
            )
        }
    }
}
