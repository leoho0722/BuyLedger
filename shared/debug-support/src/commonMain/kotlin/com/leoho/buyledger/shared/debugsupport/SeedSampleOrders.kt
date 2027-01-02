package com.leoho.buyledger.shared.debugsupport

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.ionspin.kotlin.bignum.decimal.toBigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus

/** 韓元 */
private val krw = CurrencyCode("KRW")

/** 日圓 */
private val jpy = CurrencyCode("JPY")

/**
 * 涵蓋多種狀態、幣別、訂單來源與付款方式的 8 筆訂單
 *
 * @property values 組裝訂單的欄位與日期
 */
internal class SeedSampleOrders(private val values: SeedOrderValues) {

    /** 由訂單來源帶入的平台手續費 */
    private val platformFee = OrderFeeEntry(
        name = "平台手續費",
        calculation = FeeCalculation.RATE,
        rateBase = FeeRateBase.CHARGED_AMOUNT,
        rounding = FeeRounding.ROUND_UP,
        value = "0.03".toBigDecimal(),
        origin = FeeEntryOrigin.ORDER_SOURCE,
    )

    /**
     * 建立全部的訂單，沒有歸團
     *
     * @return 8 筆訂單，由新到舊
     */
    fun fullOrders(): List<LedgerOrder> = newerOrders() + olderOrders()

    /**
     * 較新的 4 筆訂單
     *
     * @return 4 至 9 天前的訂單
     */
    private fun newerOrders(): List<LedgerOrder> = listOf(
        makeOrder(
            id = "BL-2604-018",
            customer = values.makeCustomer("林書宇", "SY", CustomerTier.VIP),
            status = OrderStatus.SHIPPING,
            currency = krw,
            daysBefore = 4,
            items = listOf(
                makeItem(1, "Tamburins 香水 Chamo 50ml", unitPrice = 95_000),
                makeItem(2, "Gentle Monster Her 02", unitPrice = 295_000),
            ),
            itemCost = "8892",
            internationalShipping = 320,
            chargedAmount = 11_800,
        ).copy(
            domesticShipping = 80.toBigDecimal(),
            notes = "客戶指定到貨後先拍照確認，再安排出貨。",
        ),
        makeOrder(
            id = "BL-2604-017",
            customer = values.makeCustomer("Mika 周", "MZ"),
            status = OrderStatus.PURCHASED,
            currency = jpy,
            daysBefore = 6,
            items = listOf(makeItem(3, "Snidel 春季針織外套 (M)", unitPrice = 18_700)),
            itemCost = "3936.35",
            internationalShipping = 380,
            chargedAmount = 4_980,
        ).copy(orderSource = "官方網站", categories = listOf("服飾"), paymentMethod = "銀行轉帳"),
        makeOrder(
            id = "BL-2604-016",
            customer = values.makeCustomer("Ariel 陳", "AC"),
            status = OrderStatus.DELIVERED,
            currency = krw,
            daysBefore = 8,
            items = listOf(
                makeItem(4, "Aesop Rōzu Eau de Parfum 50ml", unitPrice = 220_000),
                makeItem(5, "Hera Black Cushion #21", unitPrice = 68_000, quantity = 2),
            ),
            itemCost = "8116.8",
            internationalShipping = 290,
            chargedAmount = 9_890,
        ).copy(orderSource = "Instagram", feeEntries = listOf(values.cardFee, platformFee)),
        makeOrder(
            id = "BL-2604-015",
            customer = values.makeCustomer("Joyce 黃", "JH", CustomerTier.VIP),
            status = OrderStatus.QUOTING,
            currency = CurrencyCode("EUR"),
            daysBefore = 9,
            items = listOf(makeItem(6, "Polène Numéro Un Nano 米色", unitPrice = 390)),
            itemCost = "13728",
            internationalShipping = 850,
            chargedAmount = 0,
        ).copy(
            orderSource = "代購社團",
            categories = listOf("精品"),
            paymentMethod = "",
            notes = "報價中，待客戶確認顏色後再下單。",
        ),
    )

    /**
     * 較舊的 4 筆訂單
     *
     * @return 10 至 18 天前的訂單
     */
    private fun olderOrders(): List<LedgerOrder> = listOf(
        makeOrder(
            id = "BL-2604-014",
            customer = values.makeCustomer("Vivi 王", "VW"),
            status = OrderStatus.CONFIRMED,
            currency = jpy,
            daysBefore = 10,
            items = listOf(
                makeItem(7, "Sulwhasoo 滋陰生 60ml", unitPrice = 27_000),
                makeItem(8, "Innisfree 綠茶精華 80ml", unitPrice = 4_500),
            ),
            itemCost = "6630.75",
            internationalShipping = 320,
            chargedAmount = 8_650,
        ).copy(
            domesticShipping = 250.toBigDecimal(),
            paymentMethod = "LINE Pay",
            notes = "已收訂金，尾款到貨後結清。",
        ),
        makeOrder(
            id = "BL-2604-013",
            customer = values.makeCustomer("Iris 楊", "IY", CustomerTier.NEW),
            status = OrderStatus.DELIVERED,
            currency = CurrencyCode("USD"),
            daysBefore = 12,
            items = listOf(makeItem(9, "Le Labo Santal 33 50ml", unitPrice = 218)),
            itemCost = "7074.1",
            internationalShipping = 380,
            chargedAmount = 8_420,
        ).copy(
            orderSource = "官方網站",
            paymentMethod = "Apple Pay",
            feeEntries = listOf(values.cardFee, platformFee),
        ),
        makeOrder(
            id = "BL-2604-012",
            customer = values.makeCustomer("林書宇", "SY", CustomerTier.VIP),
            status = OrderStatus.DELIVERED,
            currency = krw,
            daysBefore = 15,
            items = listOf(makeItem(10, "Adererror 標準 Logo Tee 黑", unitPrice = 89_000, quantity = 2)),
            itemCost = "4058.4",
            internationalShipping = 280,
            chargedAmount = 5_680,
        ).copy(
            domesticShipping = 60.toBigDecimal(),
            orderSource = "Instagram",
            categories = listOf("服飾"),
        ),
        makeOrder(
            id = "BL-2604-011",
            customer = values.makeCustomer("Mika 周", "MZ"),
            status = OrderStatus.SHIPPING,
            currency = krw,
            daysBefore = 18,
            items = listOf(
                makeItem(11, "Hince 絲絨唇釉 #07", unitPrice = 22_000),
                makeItem(12, "Matin Kim 寬版牛仔褲 (S)", unitPrice = 79_000),
            ),
            itemCost = "2302.8",
            internationalShipping = 300,
            chargedAmount = 4_360,
        ).copy(
            domesticShipping = 60.toBigDecimal(),
            orderSource = "Instagram",
            categories = listOf("美妝", "服飾"),
            notes = "原訂單 A 備註。\n----------\n原訂單 B 備註。",
            mergedSourceIds = listOf("BL-2603-905", "BL-2603-906"),
        ),
    )

    /**
     * 建立一筆訂單，其他欄位是固定值：蝦皮、美妝、信用卡、沒有國內運費、待收款
     *
     * @param id 訂單編號
     * @param customer 客戶
     * @param status 訂單狀態
     * @param currency 商品的幣別
     * @param daysBefore 訂單日期在基準時間的幾天前
     * @param items 商品
     * @param itemCost 折合新台幣的商品成本
     * @param internationalShipping 國際運費
     * @param chargedAmount 實際收款金額
     * @return 訂單
     */
    private fun makeOrder(
        id: String,
        customer: LedgerCustomer,
        status: OrderStatus,
        currency: CurrencyCode,
        daysBefore: Int,
        items: List<LedgerOrderItem>,
        itemCost: String,
        internationalShipping: Int,
        chargedAmount: Int,
    ) = LedgerOrder(
        id = id,
        customer = customer,
        status = status,
        currency = currency,
        date = values.daysBefore(daysBefore),
        items = items,
        itemCost = itemCost.toBigDecimal(),
        domesticShipping = BigDecimal.ZERO,
        internationalShipping = internationalShipping.toBigDecimal(),
        foreignDomesticShipping = BigDecimal.ZERO,
        chargedAmount = chargedAmount.toBigDecimal(),
        cardlessDeductionAmount = BigDecimal.ZERO,
        cardlessSupplementAmount = BigDecimal.ZERO,
        orderSource = "蝦皮",
        categories = listOf("美妝"),
        paymentMethod = "信用卡",
        notes = "",
        reconciliationStatus = "",
        campaignNames = emptyList(),
        paymentReceiptStatus = PaymentReceiptStatus.PENDING,
        photos = emptyList(),
        mergedSourceIds = emptyList(),
        feeEntries = listOf(values.cardFee),
    )

    /**
     * 建立商品，識別碼由編號決定
     *
     * @param number 商品的編號，不超過 255
     * @param name 商品名稱
     * @param unitPrice 原始幣別的單價
     * @param quantity 數量
     * @return 商品
     */
    private fun makeItem(
        number: Int,
        name: String,
        unitPrice: Int,
        quantity: Int = 1,
    ) = LedgerOrderItem(
        id = "00000000-0000-0000-0000-${number.toString(radix = 16).uppercase().padStart(length = 12, padChar = '0')}",
        name = name,
        quantity = quantity,
        unitPrice = unitPrice.toBigDecimal(),
    )
}
