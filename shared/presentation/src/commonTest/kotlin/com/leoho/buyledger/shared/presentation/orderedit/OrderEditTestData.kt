package com.leoho.buyledger.shared.presentation.orderedit

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import kotlin.time.Instant

// 訂單表單測試共用的訂單與主檔

/**
 * 十進位數值
 *
 * @param text 數值的文字
 * @return 數值
 */
internal fun amount(text: String): BigDecimal = BigDecimal.parseString(text)

/**
 * 蝦皮、官網與只收轉帳的 IG，以及三種分類的付款方式
 *
 * 「刷卡手續費」會帶入新訂單
 */
internal val formCatalog = LookupCatalog(
    orderSourceInfos = listOf(
        OrderSourceInfo(
            name = "蝦皮",
            fees = listOf(FeeItemValue("平台手續費", amount("0.05"))),
            acceptedPaymentMethods = listOf(
                AcceptedPaymentMethod("信用卡", listOf(FeeItemValue("金流手續費", amount("0.02")))),
                AcceptedPaymentMethod("無卡分期", emptyList()),
                AcceptedPaymentMethod("銀行轉帳", emptyList()),
            ),
        ),
        OrderSourceInfo(
            name = "官網",
            fees = emptyList(),
            acceptedPaymentMethods = listOf(
                AcceptedPaymentMethod("信用卡", listOf(FeeItemValue("金流手續費", amount("0.0275")))),
            ),
        ),
        OrderSourceInfo(
            name = "IG",
            fees = emptyList(),
            acceptedPaymentMethods = listOf(AcceptedPaymentMethod("銀行轉帳", emptyList())),
        ),
    ),
    categories = listOf("食品", "玩具"),
    paymentMethods = listOf(
        PaymentMethodInfo("信用卡", PaymentMethodFlags(isCardless = false, isBankTransfer = false)),
        PaymentMethodInfo("無卡分期", PaymentMethodFlags(isCardless = true, isBankTransfer = false)),
        PaymentMethodInfo("銀行轉帳", PaymentMethodFlags(isCardless = false, isBankTransfer = true)),
    ),
    reconciliationStatuses = listOf("待對帳"),
    feeItems = listOf(
        formFeeItem("平台手續費"),
        formFeeItem("金流手續費"),
        formFeeItem("刷卡手續費", defaultValue = "0.015", appliesToNewOrders = true),
        formFeeItem("包材費", calculation = FeeCalculation.FIXED_AMOUNT, defaultValue = "30"),
    ),
)

/**
 * 費用項目主檔
 *
 * @param name 名稱
 * @param calculation 計算方式
 * @param defaultValue 預設值；比例是小數
 * @param appliesToNewOrders 是否帶入新訂單
 * @return 以收款金額為基準、不捨入的費用項目
 */
internal fun formFeeItem(
    name: String,
    calculation: FeeCalculation = FeeCalculation.RATE,
    defaultValue: String = "0",
    appliesToNewOrders: Boolean = false,
): FeeItemInfo = FeeItemInfo(
    name = name,
    calculation = calculation,
    rateBase = FeeRateBase.CHARGED_AMOUNT,
    rounding = FeeRounding.UNROUNDED,
    defaultValue = amount(defaultValue),
    appliesToNewOrders = appliesToNewOrders,
)

/**
 * 依主檔建立一筆費用
 *
 * @param name 費用項目名稱
 * @param value 數值；比例是小數
 * @param origin 費用來源
 * @return 費用
 */
internal fun formFee(
    name: String,
    value: String,
    origin: FeeEntryOrigin = FeeEntryOrigin.OTHER,
): OrderFeeEntry = OrderFeeEntry(formCatalog.feeItems.first { it.name == name }, amount(value), origin)

/**
 * 一筆蝦皮信用卡的既有訂單
 *
 * @param id 訂單編號
 * @param customerName 客戶名稱
 * @param orderSource 訂單來源
 * @param categories 商品類別
 * @param paymentMethod 付款方式
 * @param status 訂單狀態
 * @param currency 幣別代碼
 * @param date 訂單日期
 * @param chargedAmount 收款金額
 * @param cardlessDeductionAmount 無卡折抵
 * @param cardlessSupplementAmount 無卡補款
 * @param reconciliationStatus 對帳狀態
 * @param campaignNames 所屬開團
 * @param feeEntries 費用
 * @param notes 備註
 * @param mergedSourceIds 合併來源
 * @return 訂單，照片是空清單
 */
internal fun formOrder(
    id: String = "BL-001",
    customerName: String = "王小明",
    orderSource: String = "蝦皮",
    categories: List<String> = listOf("食品"),
    paymentMethod: String = "信用卡",
    status: OrderStatus = OrderStatus.QUOTING,
    currency: String = "TWD",
    date: Instant = taipeiTime("2026-05-10T09:30:15"),
    chargedAmount: String = "1000",
    cardlessDeductionAmount: String = "0",
    cardlessSupplementAmount: String = "0",
    reconciliationStatus: String = "",
    campaignNames: List<String> = emptyList(),
    feeEntries: List<OrderFeeEntry> = emptyList(),
    notes: String = "",
    mergedSourceIds: List<String> = emptyList(),
): LedgerOrder = LedgerOrder(
    id = id,
    customer = LedgerCustomer(customerName, customerName.take(2), CustomerTier.REGULAR),
    status = status,
    currency = CurrencyCode(currency),
    date = date,
    items = listOf(LedgerOrderItem("ITEM-1", "零食組", 2, amount("150"))),
    itemCost = amount("300"),
    domesticShipping = amount("60"),
    internationalShipping = amount("80"),
    foreignDomesticShipping = amount("20"),
    chargedAmount = amount(chargedAmount),
    cardlessDeductionAmount = amount(cardlessDeductionAmount),
    cardlessSupplementAmount = amount(cardlessSupplementAmount),
    orderSource = orderSource,
    categories = categories,
    paymentMethod = paymentMethod,
    notes = notes,
    reconciliationStatus = reconciliationStatus,
    campaignNames = campaignNames,
    paymentReceiptStatus = PaymentReceiptStatus.PENDING,
    photos = emptyList(),
    mergedSourceIds = mergedSourceIds,
    feeEntries = feeEntries,
)

/**
 * 照片參照
 *
 * @param hash 雜湊
 * @return 位元組數固定的照片參照
 */
internal fun photoRef(hash: String): PhotoRef = PhotoRef(sha256 = hash, byteCount = 100)

/**
 * 開團
 *
 * @param name 名稱
 * @param status 保存的狀態
 * @param closeDate 結單日
 * @return 開團
 */
internal fun formCampaign(
    name: String,
    status: CampaignStatus = CampaignStatus.ONGOING,
    closeDate: Instant? = null,
): Campaign = Campaign(
    id = "CAMPAIGN-$name",
    name = name,
    openDate = taipeiTime("2026-05-01T00:00:00"),
    closeDate = closeDate,
    status = status,
    settledDate = null,
    notes = "",
)
