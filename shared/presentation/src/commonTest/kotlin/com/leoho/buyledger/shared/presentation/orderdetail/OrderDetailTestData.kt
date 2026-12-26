package com.leoho.buyledger.shared.presentation.orderdetail

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import kotlin.time.Instant

/** 把名稱拆成數字段與其他段 */
private val textRuns = Regex("[0-9]+|[^0-9]+")

/** 數字依數值比較的名稱排序，讓測試不受平台的排序規則影響 */
internal val numericCollator = NameCollator { lhs, rhs ->
    val left = textRuns.findAll(lhs).map { it.value }.toList()
    val right = textRuns.findAll(rhs).map { it.value }.toList()
    left.zip(right)
        .map { (leftRun, rightRun) ->
            val leftNumber = leftRun.toLongOrNull()
            val rightNumber = rightRun.toLongOrNull()
            if (leftNumber != null && rightNumber != null) {
                leftNumber.compareTo(rightNumber)
            } else {
                leftRun.compareTo(rightRun)
            }
        }
        .firstOrNull { it != 0 } ?: left.size.compareTo(right.size)
}

/**
 * 依指定順序排列名稱的排序規則，用來固定中文名稱的順序
 *
 * @param names 依順序排列的名稱
 * @return 排序規則
 */
internal fun orderedCollator(vararg names: String): NameCollator =
    NameCollator { lhs, rhs -> names.indexOf(lhs).compareTo(names.indexOf(rhs)) }

/**
 * 由字串建立金額
 *
 * @param text 十進位字串
 * @return 金額
 */
internal fun amount(text: String): BigDecimal = BigDecimal.parseString(text)

/**
 * 建立一筆測試訂單，金額預設都是 0
 *
 * @param id 訂單編號
 * @param customerName 客戶名稱
 * @param status 訂單狀態
 * @param currency 交易幣別
 * @param date 訂單日期
 * @param items 商品
 * @param itemCost 商品成本
 * @param domesticShipping 國內運費
 * @param internationalShipping 國際運費
 * @param foreignDomesticShipping 來源國當地運費
 * @param chargedAmount 向客戶收取金額
 * @param cardlessDeductionAmount 無卡折抵金額
 * @param cardlessSupplementAmount 無卡補款金額
 * @param orderSource 訂單來源
 * @param categories 商品類別
 * @param paymentMethod 付款方式
 * @param notes 備註
 * @param campaignNames 開團名稱
 * @param feeEntries 費用項目
 * @return 測試訂單
 */
internal fun testOrder(
    id: String = "A",
    customerName: String = "王小明",
    status: OrderStatus = OrderStatus.CONFIRMED,
    currency: CurrencyCode = CurrencyCode.TWD,
    date: Instant = Instant.fromEpochSeconds(0),
    items: List<LedgerOrderItem> = emptyList(),
    itemCost: String = "0",
    domesticShipping: String = "0",
    internationalShipping: String = "0",
    foreignDomesticShipping: String = "0",
    chargedAmount: String = "0",
    cardlessDeductionAmount: String = "0",
    cardlessSupplementAmount: String = "0",
    orderSource: String = "",
    categories: List<String> = emptyList(),
    paymentMethod: String = "",
    notes: String = "",
    campaignNames: List<String> = emptyList(),
    feeEntries: List<OrderFeeEntry> = emptyList(),
): LedgerOrder = LedgerOrder(
    id = id,
    customer = LedgerCustomer(name = customerName, initials = customerName.take(1), tier = CustomerTier.REGULAR),
    status = status,
    currency = currency,
    date = date,
    items = items,
    itemCost = amount(itemCost),
    domesticShipping = amount(domesticShipping),
    internationalShipping = amount(internationalShipping),
    foreignDomesticShipping = amount(foreignDomesticShipping),
    chargedAmount = amount(chargedAmount),
    cardlessDeductionAmount = amount(cardlessDeductionAmount),
    cardlessSupplementAmount = amount(cardlessSupplementAmount),
    orderSource = orderSource,
    categories = categories,
    paymentMethod = paymentMethod,
    notes = notes,
    reconciliationStatus = "",
    campaignNames = campaignNames,
    paymentReceiptStatus = PaymentReceiptStatus.PENDING,
    photos = emptyList(),
    mergedSourceIds = emptyList(),
    feeEntries = feeEntries,
)

/**
 * 建立一項測試費用
 *
 * @param name 費用名稱
 * @param value 固定金額，或小數表示的費率
 * @param calculation 計算方式
 * @param rateBase 費率的計算基準
 * @param rounding 捨入方式
 * @return 費用項目
 */
internal fun testFee(
    name: String,
    value: String,
    calculation: FeeCalculation = FeeCalculation.FIXED_AMOUNT,
    rateBase: FeeRateBase = FeeRateBase.CHARGED_AMOUNT,
    rounding: FeeRounding = FeeRounding.UNROUNDED,
): OrderFeeEntry = OrderFeeEntry(
    name = name,
    calculation = calculation,
    rateBase = rateBase,
    rounding = rounding,
    value = amount(value),
    origin = FeeEntryOrigin.OTHER,
)
