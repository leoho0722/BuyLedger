package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.LedgerDecimal
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import kotlin.time.Instant

/**
 * 把副訂單併入這張主訂單
 *
 * 金額相加，商品、照片與名稱清單以主訂單在前；客戶、狀態、幣別、訂單來源與收款進度沿用主訂單。
 * 付款方式與對帳狀態也沿用主訂單；副訂單是無卡付款而主訂單不是時，改用副訂單的
 *
 * @param secondary 要併入的副訂單
 * @param now 合併當下的時間，作為新訂單的日期
 * @param isCardless 付款方式是否為無卡付款
 * @return 合併後的新訂單；編號在儲存時才產生，這裡是空字串
 */
public fun LedgerOrder.merged(
    secondary: LedgerOrder,
    now: Instant,
    isCardless: (paymentMethod: String) -> Boolean,
): LedgerOrder {
    // 只有一方是無卡付款時，以那一方的付款方式與對帳狀態為準
    val isSecondaryPayment = nameKey(paymentMethod) != nameKey(secondary.paymentMethod) &&
        isCardless(secondary.paymentMethod) &&
        !isCardless(paymentMethod)
    val paymentSource = if (isSecondaryPayment) secondary else this

    return copy(
        id = "",
        date = now,
        items = items + secondary.items,
        itemCost = itemCost + secondary.itemCost,
        domesticShipping = domesticShipping + secondary.domesticShipping,
        internationalShipping = internationalShipping + secondary.internationalShipping,
        foreignDomesticShipping = foreignDomesticShipping + secondary.foreignDomesticShipping,
        chargedAmount = chargedAmount + secondary.chargedAmount,
        cardlessDeductionAmount = cardlessDeductionAmount + secondary.cardlessDeductionAmount,
        cardlessSupplementAmount = cardlessSupplementAmount + secondary.cardlessSupplementAmount,
        categories = (categories + secondary.categories).distinctBy(::nameKey),
        paymentMethod = paymentSource.paymentMethod,
        notes = listOf(notes, secondary.notes)
            .map { it.trimmedWhitespace() }
            .filter { it.isNotEmpty() }
            .joinToString("\n----------\n"),
        reconciliationStatus = paymentSource.reconciliationStatus,
        campaignNames = (campaignNames + secondary.campaignNames).distinctBy(::nameKey),
        photos = photos + secondary.photos,
        mergedSourceIds = listOf(id, secondary.id),
        feeEntries = mergedFeeEntries(secondary),
    )
}

/**
 * 依名稱對齊兩張訂單的費用，同名的合併成一筆
 *
 * @param secondary 副訂單
 * @return 合併後的費用清單；主訂單的依原順序在前，其後是只有副訂單有的
 */
private fun LedgerOrder.mergedFeeEntries(secondary: LedgerOrder): List<OrderFeeEntry> {
    val primaryBases = feeBaseAmounts
    val secondaryBases = secondary.feeBaseAmounts
    val primaryKeys = feeEntries.map { nameKey(it.name) }.toSet()

    val primaryEntries = feeEntries.map { entry ->
        val key = nameKey(entry.name)
        val counterpart = secondary.feeEntries.firstOrNull { nameKey(it.name) == key }
        mergedFeeEntry(entry, primaryBases, counterpart, secondaryBases)
    }
    val secondaryEntries = secondary.feeEntries
        .filter { nameKey(it.name) !in primaryKeys }
        .map { mergedFeeEntry(it, secondaryBases, counterpart = null, primaryBases) }
    return primaryEntries + secondaryEntries
}

/**
 * 合併兩張訂單的同名費用
 *
 * 規則 (計算方式、比例基準、尾數處理) 不同時改成兩筆金額相加的固定金額，合併前後的總額才不變
 *
 * @param entry 合併結果的設定與來源取自這一筆
 * @param entryBases [entry] 所屬訂單的基準金額
 * @param counterpart 另一張訂單的同名費用；沒有時數值當作 0
 * @param counterpartBases 另一張訂單的基準金額
 * @return 合併後的費用
 */
private fun mergedFeeEntry(
    entry: OrderFeeEntry,
    entryBases: FeeBaseAmounts,
    counterpart: OrderFeeEntry?,
    counterpartBases: FeeBaseAmounts,
): OrderFeeEntry {
    val hasSameRule = counterpart == null ||
        (
            counterpart.calculation == entry.calculation &&
                counterpart.rateBase == entry.rateBase &&
                counterpart.rounding == entry.rounding
            )
    if (counterpart != null && !hasSameRule) {
        return entry.asFixedAmount(entry.amount(entryBases) + counterpart.amount(counterpartBases))
    }

    val counterpartValue = counterpart?.value ?: BigDecimal.ZERO
    return when (entry.calculation) {
        FeeCalculation.FIXED_AMOUNT -> entry.copy(value = entry.value + counterpartValue)

        FeeCalculation.RATE -> mergedRate(
            entry,
            entryWeight = entryBases.amount(entry.rateBase),
            counterpartRate = counterpartValue,
            counterpartWeight = counterpartBases.amount(entry.rateBase),
        )
    }
}

/**
 * 以兩張訂單的基準金額加權平均費率，捨入到百分比的小數兩位並限制在 0 到 1
 *
 * 費率相同或只有一邊有基準金額時沿用那個費率，不捨入；兩邊都沒有基準金額時保留 [entry]
 *
 * @param entry 提供其中一個費率與其餘設定的費用
 * @param entryWeight [entry] 所屬訂單的基準金額
 * @param counterpartRate 另一張訂單的費率；沒有同名費用時是 0
 * @param counterpartWeight 另一張訂單的基準金額
 * @return 數值改成合併後費率的 [entry]
 */
private fun mergedRate(
    entry: OrderFeeEntry,
    entryWeight: BigDecimal,
    counterpartRate: BigDecimal,
    counterpartWeight: BigDecimal,
): OrderFeeEntry {
    val totalWeight = entryWeight + counterpartWeight
    if (totalWeight <= BigDecimal.ZERO) return entry

    val merged = when {
        entry.value == counterpartRate || counterpartWeight.isZero() -> entry

        entryWeight.isZero() -> entry.copy(value = counterpartRate)

        else -> {
            val weightedTotal = entry.value * entryWeight + counterpartRate * counterpartWeight
            // 不經過 `ratio`：先捨入到小數 10 位再捨入到百分比兩位，會進位兩次
            val rate = LedgerDecimal.quotient(weightedTotal, totalWeight)
            entry.replacingValueWithPercentage(LedgerDecimal.percentFromFraction(rate))
        }
    }
    return merged.clampedToValidRange()
}
