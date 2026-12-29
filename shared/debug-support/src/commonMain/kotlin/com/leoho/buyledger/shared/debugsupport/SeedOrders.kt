package com.leoho.buyledger.shared.debugsupport

import com.ionspin.kotlin.bignum.decimal.toBigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import kotlin.io.encoding.Base64

/** 一筆訂單最多的照片張數，和 App 的上限相同 */
private const val PHOTO_COUNT = 5

/** 合併時要挑選照片的訂單各有幾張，2 筆合計超過一筆訂單的上限 */
private const val MERGE_PHOTO_COUNT = 3

/** 1×1 的灰階 JPEG，每張種子照片都以它為基底 */
private const val MINIMAL_JPEG =
    "/9j/2wBDAFA3PEY8MlBGQUZaVVBfeMiCeG5uePWvuZHI////////////////////" +
        "////////////////////////////////wAALCAABAAEBAREA/8QAFAABAAAAAAAA" +
        "AAAAAAAAAAAAA//EABQQAQAAAAAAAAAAAAAAAAAAAAD/2gAIAQEAAD8Ad//Z"

/**
 * 少量、付款更正、合併與照片情境的訂單
 *
 * @property values 組裝訂單的欄位與日期
 */
internal class SeedOrders(private val values: SeedOrderValues) {

    /**
     * 當天、前一天與 7 天前各一筆，狀態各異
     *
     * @return 3 筆訂單
     */
    fun minimalOrders(): List<LedgerOrder> = listOf(
        values.makeOrder(
            id = "UITEST-MIN-001",
            customer = values.makeCustomer("林書宇", "SY", CustomerTier.VIP),
            status = OrderStatus.CONFIRMED,
            date = values.daysBefore(0),
            item = values.makeItem(101, "香水 Chamo 50ml", unitPrice = 2_800),
            itemCost = 2_800,
            chargedAmount = 4_200,
        ),
        values
            .makeOrder(
                id = "UITEST-MIN-002",
                customer = values.makeCustomer("Mika 周", "MZ"),
                status = OrderStatus.SHIPPING,
                date = values.daysBefore(1),
                item = values.makeItem(102, "春季針織外套 (M)", unitPrice = 3_600),
                itemCost = 3_600,
                chargedAmount = 5_400,
            ).copy(categories = listOf("服飾"), paymentMethod = "LINE Pay"),
        values
            .makeOrder(
                id = "UITEST-MIN-003",
                customer = values.makeCustomer("Ariel 陳", "AC"),
                status = OrderStatus.DELIVERED,
                date = values.daysBefore(7),
                item = values.makeItem(103, "氣墊粉餅 #21", unitPrice = 1_500, quantity = 2),
                itemCost = 3_000,
                chargedAmount = 4_800,
            ).copy(orderSource = "Instagram"),
    )

    /**
     * 使用無卡付款方式、帶無卡折抵與補款的訂單
     *
     * @return 1 筆訂單
     */
    fun paymentMethodCorrectionOrders(): List<LedgerOrder> = listOf(
        values
            .makeOrder(
                id = "UITEST-PMC-001",
                customer = values.makeCustomer("回溯驗收", "PM"),
                status = OrderStatus.DELIVERED,
                date = values.daysBefore(1),
                item = values.makeItem(601, "貨到付款驗收商品", unitPrice = 1_000),
                itemCost = 1_000,
                chargedAmount = 2_000,
            ).copy(
                paymentMethod = "無卡",
                cardlessDeductionAmount = 100.toBigDecimal(),
                cardlessSupplementAmount = 30.toBigDecimal(),
                foreignDomesticShipping = 120.toBigDecimal(),
            ),
    )

    /**
     * 同一位客戶、同一種幣別的可合併訂單
     *
     * @return 3 筆訂單
     */
    fun mergeCandidateOrders(): List<LedgerOrder> {
        val customer = values.makeCustomer("林書宇", "SY", CustomerTier.VIP)
        return listOf(
            values.makeOrder(
                id = "UITEST-MRG-001",
                customer = customer,
                status = OrderStatus.CONFIRMED,
                date = values.daysBefore(0),
                item = values.makeItem(201, "絲絨唇釉 #07", unitPrice = 22_000),
                itemCost = 502,
                chargedAmount = 1_200,
            ),
            values
                .makeOrder(
                    id = "UITEST-MRG-002",
                    customer = customer,
                    status = OrderStatus.PURCHASED,
                    date = values.daysBefore(2),
                    item = values.makeItem(202, "標準 Logo Tee 黑", unitPrice = 89_000, quantity = 2),
                    itemCost = 4_058,
                    chargedAmount = 5_680,
                ).copy(categories = listOf("服飾")),
            values
                .makeOrder(
                    id = "UITEST-MRG-003",
                    customer = customer,
                    status = OrderStatus.SHIPPING,
                    date = values.daysBefore(4),
                    item = values.makeItem(203, "寬版牛仔褲 (S)", unitPrice = 79_000),
                    itemCost = 1_801,
                    chargedAmount = 3_100,
                ).copy(categories = listOf("服飾")),
        ).map { it.copy(currency = CurrencyCode("KRW")) }
    }

    /**
     * 照片合計超過張數上限的 2 筆可合併訂單
     *
     * @return 主檔、2 筆訂單與它們各 3 張的照片，每張的內容都不同
     */
    fun mergePhotoOrders(): LedgerSeed {
        val orders = mergeCandidateOrders().take(2)
        return LedgerSeed(
            lookups = SeedLookups.basic(),
            orders = orders,
            photosByOrderId = orders.withIndex().associate { (position, order) ->
                order.id to List(MERGE_PHOTO_COUNT) { makePhoto(position * MERGE_PHOTO_COUNT + it) }
            },
        )
    }

    /**
     * 照片達到張數上限的訂單
     *
     * @return 主檔、1 筆訂單與它的 5 張照片
     */
    fun photographedOrder(): LedgerSeed {
        val order = values
            .makeOrder(
                id = "UITEST-PHT-001",
                customer = values.makeCustomer("Joyce 黃", "JH", CustomerTier.VIP),
                status = OrderStatus.ARRIVED,
                date = values.daysBefore(1),
                item = values.makeItem(301, "手拿包 米色", unitPrice = 13_700),
                itemCost = 13_700,
                chargedAmount = 18_500,
            ).copy(categories = listOf("精品"))
        return LedgerSeed(
            lookups = SeedLookups.basic(),
            orders = listOf(order),
            photosByOrderId = mapOf(order.id to List(PHOTO_COUNT, ::makePhoto)),
        )
    }

    /**
     * 建立一張照片；在 JPEG 開頭之後插入帶有順序的註解區段，每張的內容才不同
     *
     * @param index 照片的順序
     * @return JPEG 的內容
     */
    private fun makePhoto(index: Int): ByteArray {
        val base = Base64.decode(MINIMAL_JPEG)
        val comment = byteArrayOf(0xFF.toByte(), 0xFE.toByte(), 0x00, 0x03, index.toByte())
        return base.copyOfRange(0, 2) + comment + base.copyOfRange(2, base.size)
    }
}
