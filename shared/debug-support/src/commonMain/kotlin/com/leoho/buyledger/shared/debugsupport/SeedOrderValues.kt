package com.leoho.buyledger.shared.debugsupport

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.ionspin.kotlin.bignum.decimal.toBigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import kotlinx.datetime.DateTimeUnit
import kotlinx.datetime.TimeZone
import kotlin.time.Instant

/**
 * 組裝種子的訂單、客戶與商品，日期以 UTC 從基準時間推導
 *
 * @param referenceTime 推導所有日期的基準時間
 */
internal class SeedOrderValues(referenceTime: Instant) {

    /** 種子的日期使用的日曆 */
    private val calendar = LedgerCalendar(TimeZone.UTC, firstWeekday = 1)

    /** 基準時間當天在 UTC 的零時 */
    private val today: Instant = calendar.startOfDay(calendar.localDate(referenceTime))

    /** 每筆種子訂單都有的刷卡手續費，和種子的費用項目相同 */
    val cardFee: OrderFeeEntry = OrderFeeEntry(
        name = "刷卡手續費",
        calculation = FeeCalculation.RATE,
        rateBase = FeeRateBase.FOREIGN_CARD_PAYMENT,
        rounding = FeeRounding.UNROUNDED,
        value = "0.015".toBigDecimal(),
        origin = FeeEntryOrigin.OTHER,
    )

    /**
     * 推導基準時間往前若干天的零時
     *
     * @param days 往前推的天數；負數是往後推
     * @return UTC 的零時
     */
    fun daysBefore(days: Int): Instant = calendar.adding(-days, DateTimeUnit.DAY, today)

    /**
     * 推導基準時間往前若干個月的零時
     *
     * @param months 往前推的月數；當月沒有同一天時是月底
     * @return UTC 的零時
     */
    fun monthsBefore(months: Int): Instant = calendar.adding(-months, DateTimeUnit.MONTH, today)

    /**
     * 建立只有一項商品的訂單，其他欄位都是固定值，不同的欄位以 `copy` 改寫
     *
     * 固定值是新台幣、蝦皮、美妝、信用卡、國內運費 60、國際運費 280、待收款，沒有歸團
     *
     * @param id 訂單編號
     * @param customer 客戶
     * @param status 訂單狀態
     * @param date 訂單日期
     * @param item 商品
     * @param itemCost 折合新台幣的商品成本
     * @param chargedAmount 實際收款金額
     * @return 訂單
     */
    fun makeOrder(
        id: String,
        customer: LedgerCustomer,
        status: OrderStatus,
        date: Instant,
        item: LedgerOrderItem,
        itemCost: Int,
        chargedAmount: Int,
    ): LedgerOrder = LedgerOrder(
        id = id,
        customer = customer,
        status = status,
        currency = CurrencyCode.TWD,
        date = date,
        items = listOf(item),
        itemCost = itemCost.toBigDecimal(),
        domesticShipping = 60.toBigDecimal(),
        internationalShipping = 280.toBigDecimal(),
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
        feeEntries = listOf(cardFee),
    )

    /**
     * 建立客戶
     *
     * @param name 顯示名稱
     * @param initials 頭像縮寫
     * @param tier 客戶分級
     * @return 客戶
     */
    fun makeCustomer(
        name: String,
        initials: String,
        tier: CustomerTier = CustomerTier.REGULAR,
    ): LedgerCustomer = LedgerCustomer(name, initials, tier)

    /**
     * 建立商品，識別碼由 [seed] 推導
     *
     * @param seed 決定識別碼的固定序號
     * @param name 商品名稱
     * @param unitPrice 原始幣別的單價
     * @param quantity 數量
     * @return 商品
     */
    fun makeItem(
        seed: Int,
        name: String,
        unitPrice: Int,
        quantity: Int = 1,
    ): LedgerOrderItem = LedgerOrderItem(
        id = "0000BEEF-0000-4000-8000-${seed.toString().padStart(length = 12, padChar = '0')}",
        name = name,
        quantity = quantity,
        unitPrice = unitPrice.toBigDecimal(),
    )
}
