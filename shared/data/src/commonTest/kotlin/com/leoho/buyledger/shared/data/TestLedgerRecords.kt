package com.leoho.buyledger.shared.data

import com.ionspin.kotlin.bignum.decimal.toBigDecimal
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.PhotoRef
import kotlin.time.Instant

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

internal fun makeFeeItem(name: String) = FeeItemInfo(
    name = name,
    calculation = FeeCalculation.RATE,
    rateBase = FeeRateBase.CHARGED_AMOUNT,
    rounding = FeeRounding.ROUND_HALF_UP,
    defaultValue = 0.05.toBigDecimal(),
    appliesToNewOrders = true,
)

/** 每一種清單都有多個項目的訂單，順序都不是字母順序 */
internal fun makeFullOrder(id: String): LedgerOrder = makeOrder(id).copy(
    items = listOf("Item C", "Item A", "Item B").mapIndexed { index, name ->
        LedgerOrderItem(id = "item-$name", name = name, quantity = index + 1, unitPrice = "1${index}.5".toBigDecimal())
    },
    categories = listOf("Category 2", "Category 1"),
    campaignNames = listOf("Campaign 2", "Campaign 1"),
    mergedSourceIds = listOf("M2", "M1"),
    photos = listOf(PhotoRef("b".repeat(64), 20), PhotoRef("a".repeat(64), 10)),
    feeEntries = listOf("Fee 2", "Fee 1").map { name ->
        OrderFeeEntry(makeFeeItem(name), value = "0.015".toBigDecimal(), origin = FeeEntryOrigin.ORDER_SOURCE)
    },
)
