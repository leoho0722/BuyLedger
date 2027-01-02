package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace

/**
 * 依付款方式的分類整理訂單的付款欄位
 *
 * 折抵與補款只有無卡付款才有，負數歸零，折抵不超過收款金額；對帳狀態只有無卡付款與銀行匯款才有，
 * 保留時去掉頭尾空白
 *
 * @param flags 訂單付款方式的分類
 * @return 整理過付款欄位的訂單
 */
public fun LedgerOrder.applyingPaymentMethodFlags(flags: PaymentMethodFlags): LedgerOrder {
    val zero = BigDecimal.ZERO
    val needsReconciliation = flags.isCardless || flags.isBankTransfer
    return copy(
        cardlessDeductionAmount = if (flags.isCardless) {
            minOf(maxOf(chargedAmount, zero), maxOf(cardlessDeductionAmount, zero))
        } else {
            zero
        },
        cardlessSupplementAmount = if (flags.isCardless) maxOf(cardlessSupplementAmount, zero) else zero,
        reconciliationStatus = if (needsReconciliation) reconciliationStatus.trimmedWhitespace() else "",
    )
}

/**
 * 把類別 [oldName] 改名為 [newName]；已有 [newName] 時不去除重複
 *
 * @param oldName 原本的類別名稱，以 [nameKey] 比對
 * @param newName 新的類別名稱
 * @return 改名後的訂單
 */
public fun LedgerOrder.renamingCategory(oldName: String, newName: String): LedgerOrder =
    copy(categories = categories.renaming(oldName, newName))

/**
 * 把開團 [oldName] 改名為 [newName]；已有 [newName] 時不去除重複
 *
 * @param oldName 原本的開團名稱，以 [nameKey] 比對
 * @param newName 新的開團名稱
 * @return 改名後的訂單
 */
public fun LedgerOrder.renamingCampaign(oldName: String, newName: String): LedgerOrder =
    copy(campaignNames = campaignNames.renaming(oldName, newName))

/**
 * 移除開團 [name]
 *
 * @param name 開團名稱，以 [nameKey] 比對
 * @return 移除後的訂單
 */
public fun LedgerOrder.removingCampaign(name: String): LedgerOrder {
    val key = nameKey(name)
    return copy(campaignNames = campaignNames.filter { nameKey(it) != key })
}

/**
 * 把費用 [oldName] 改名為 [newName]
 *
 * 已有另一筆 [newName] 時併入那一筆，位置與來源以它為準
 *
 * @param oldName 原本的費用名稱，以 [nameKey] 比對
 * @param newName 新的費用名稱
 * @return 改名後的訂單；沒有 [oldName] 時是原訂單
 */
public fun LedgerOrder.renamingFeeItem(oldName: String, newName: String): LedgerOrder {
    val oldKey = nameKey(oldName)
    val newKey = nameKey(newName)
    val renamedIndex = feeEntries.indexOfFirst { nameKey(it.name) == oldKey }
    if (renamedIndex < 0) return this

    val renamed = feeEntries[renamedIndex].copy(name = newName)
    val keptIndex = feeEntries.indices.firstOrNull { it != renamedIndex && nameKey(feeEntries[it].name) == newKey }
    val entries = feeEntries.toMutableList()
    if (keptIndex == null) {
        entries[renamedIndex] = renamed
    } else {
        entries[keptIndex] = feeEntries[keptIndex].combined(renamed, feeBaseAmounts)
        entries.removeAt(renamedIndex)
    }
    return copy(feeEntries = entries)
}

/**
 * 把等於 [oldName] 的名稱換成 [newName]
 *
 * @param oldName 要換掉的名稱，以 [nameKey] 比對
 * @param newName 新名稱
 * @return 換過的清單，順序與筆數不變
 */
private fun List<String>.renaming(oldName: String, newName: String): List<String> {
    val oldKey = nameKey(oldName)
    return map { if (nameKey(it) == oldKey) newName else it }
}
