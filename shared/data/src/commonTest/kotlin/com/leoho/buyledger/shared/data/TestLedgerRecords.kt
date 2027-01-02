package com.leoho.buyledger.shared.data

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.ionspin.kotlin.bignum.decimal.toBigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.PhotoRef
import kotlin.time.Instant

/**
 * 建立測試用的開團
 *
 * @param id 開團的識別碼
 * @param name 開團名稱
 * @param openDate 開團日期
 * @return 仍在收單、沒有結單與結團日期的 [Campaign]
 */
internal fun makeCampaign(
    id: String,
    name: String = "Campaign",
    openDate: Instant = Instant.fromEpochMilliseconds(1_700_000_000_000),
) = Campaign(
    id = id,
    name = name,
    openDate = openDate,
    closeDate = null,
    status = CampaignStatus.ONGOING,
    settledDate = null,
    notes = "",
)

/**
 * 建立測試用的費用項目，新訂單自動帶入
 *
 * @param name 費用項目名稱
 * @return 以收款金額為基準、預設比例 5%、四捨五入到整數的 [FeeItemInfo]
 */
internal fun makeFeeItem(name: String) = FeeItemInfo(
    name = name,
    calculation = FeeCalculation.RATE,
    rateBase = FeeRateBase.CHARGED_AMOUNT,
    rounding = FeeRounding.ROUND_HALF_UP,
    defaultValue = 0.05.toBigDecimal(),
    appliesToNewOrders = true,
)

/**
 * 建立每一種清單都有多個項目的訂單
 *
 * @param id 訂單編號
 * @return 各清單的順序都不是字母順序的 [LedgerOrder]
 */
internal fun makeFullOrder(id: String): LedgerOrder = makeOrder(id).copy(
    items = listOf("Item C", "Item A", "Item B").mapIndexed { index, name ->
        LedgerOrderItem(id = "item-$name", name = name, quantity = index + 1, unitPrice = "1$index.5".toBigDecimal())
    },
    categories = listOf("Category 2", "Category 1"),
    campaignNames = listOf("Campaign 2", "Campaign 1"),
    mergedSourceIds = listOf("M2", "M1"),
    photos = listOf(PhotoRef("b".repeat(64), 20), PhotoRef("a".repeat(64), 10)),
    feeEntries = listOf("Fee 2", "Fee 1").map { name ->
        OrderFeeEntry(makeFeeItem(name), value = "0.015".toBigDecimal(), origin = FeeEntryOrigin.ORDER_SOURCE)
    },
)

/**
 * 建立每種資料表與清單都有資料的資料集
 *
 * @return 各清單都有一筆的 [LedgerDataset]
 */
internal fun makeFullDataset() = LedgerDataset(
    categories = listOf("Tea"),
    paymentMethods = listOf(
        PaymentMethodInfo("Cash", PaymentMethodFlags(isCardless = false, isBankTransfer = false)),
    ),
    orderSources = listOf(
        OrderSourceInfo(
            name = "Shop",
            fees = listOf(FeeItemValue("Fee", BigDecimal.ONE)),
            acceptedPaymentMethods = listOf(
                AcceptedPaymentMethod("Cash", listOf(FeeItemValue("Fee", BigDecimal.ONE))),
            ),
        ),
    ),
    reconciliationStatuses = listOf("Done"),
    feeItems = listOf(makeFeeItem("Fee")),
    campaigns = listOf(makeCampaign("C1")),
    reminderLinks = listOf(CampaignReminderLink("C1", "event", Instant.fromEpochMilliseconds(0))),
    orders = listOf(makeFullOrder("A1")),
)
