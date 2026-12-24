package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import kotlin.time.Instant

/** 「が」的組合寫法，只有一個字元；字串和 [DECOMPOSED_NAME] 不同，但是同一個字 */
internal const val COMPOSED_NAME = "\u304C"

/** 「が」的分解寫法，由「か」加上結合濁點組成 */
internal const val DECOMPOSED_NAME = "\u304B\u3099"

/**
 * 測試用的十進位數值
 *
 * @param text 十進位的文字，例如 `0.05`
 * @return 解析後的 [BigDecimal]
 */
internal fun decimal(text: String): BigDecimal = BigDecimal.parseString(text)

/**
 * 測試用的訂單，只指定和測試有關的欄位
 *
 * @param id 訂單編號
 * @param customerName 客戶名稱
 * @param status 訂單狀態
 * @param date 訂單日期
 * @param itemCost 商品成本
 * @param chargedAmount 向客戶收取的金額
 * @param categories 商品類別名稱
 * @param paymentMethod 付款方式名稱
 * @param campaignNames 所屬的開團名稱
 * @param feeEntries 費用清單
 * @return 以這些參數建立的 [LedgerOrder]，幣別是新台幣，沒有商品與照片
 */
internal fun makeOrder(
    id: String = "order",
    customerName: String = "Amy",
    status: OrderStatus = OrderStatus.CONFIRMED,
    date: Instant = Instant.parse("2026-12-01T00:00:00Z"),
    itemCost: BigDecimal = BigDecimal.ZERO,
    chargedAmount: BigDecimal = BigDecimal.ZERO,
    categories: List<String> = emptyList(),
    paymentMethod: String = "",
    campaignNames: List<String> = emptyList(),
    feeEntries: List<OrderFeeEntry> = emptyList(),
) = LedgerOrder(
    id = id,
    customer = LedgerCustomer(name = customerName, initials = "", tier = CustomerTier.REGULAR),
    status = status,
    currency = CurrencyCode.TWD,
    date = date,
    items = emptyList(),
    itemCost = itemCost,
    domesticShipping = BigDecimal.ZERO,
    internationalShipping = BigDecimal.ZERO,
    foreignDomesticShipping = BigDecimal.ZERO,
    chargedAmount = chargedAmount,
    cardlessDeductionAmount = BigDecimal.ZERO,
    cardlessSupplementAmount = BigDecimal.ZERO,
    orderSource = "",
    categories = categories,
    paymentMethod = paymentMethod,
    notes = "",
    reconciliationStatus = "",
    campaignNames = campaignNames,
    paymentReceiptStatus = PaymentReceiptStatus.PENDING,
    photos = emptyList(),
    mergedSourceIds = emptyList(),
    feeEntries = feeEntries,
)

/**
 * 測試用的比例費用
 *
 * @param name 費用名稱
 * @param value 費用比例，存小數，0.05 是 5%
 * @param rateBase 比例乘上的基準金額
 * @param rounding 尾數處理方式
 * @return 計算方式是比例、來源是 [FeeEntryOrigin.OTHER] 的費用
 */
internal fun makeRateFee(
    name: String = "Fee",
    value: BigDecimal,
    rateBase: FeeRateBase = FeeRateBase.CHARGED_AMOUNT,
    rounding: FeeRounding = FeeRounding.UNROUNDED,
) = OrderFeeEntry(
    name = name,
    calculation = FeeCalculation.RATE,
    rateBase = rateBase,
    rounding = rounding,
    value = value,
    origin = FeeEntryOrigin.OTHER,
)
