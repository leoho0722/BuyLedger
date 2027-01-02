package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.LookupNameOrdering
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace

/**
 * 檢查費用項目的名稱與預設值，先檢查名稱再檢查預設值
 *
 * @return 第一個違反的規則；全部合法時為 `null`
 */
public fun FeeItemInfo.violation(): FeeItemViolation? {
    if (name.trimmedWhitespace().isEmpty()) return FeeItemViolation.EMPTY_NAME
    if (calculation.isValid(defaultValue)) return null
    return when (calculation) {
        FeeCalculation.RATE -> FeeItemViolation.RATE_OUT_OF_RANGE
        FeeCalculation.FIXED_AMOUNT -> FeeItemViolation.NEGATIVE_FIXED_AMOUNT
    }
}

/**
 * [value] 是否在這個計算方式允許的範圍：比例是 0 到 1 (含兩端)，固定金額不可為負
 *
 * @param value 比例 (小數) 或固定金額
 * @return 在允許的範圍內時為 `true`
 */
public fun FeeCalculation.isValid(value: BigDecimal): Boolean = when (this) {
    FeeCalculation.RATE -> value >= BigDecimal.ZERO && value <= BigDecimal.ONE
    FeeCalculation.FIXED_AMOUNT -> value >= BigDecimal.ZERO
}

/**
 * 找出擋住把這個費用項目改成 [edited] 的計算方式的訂單來源
 *
 * 訂單來源自身的費用或任一付款方式的費用有這個費用項目的名稱，就算引用
 *
 * @param edited 表單送出的值，這裡只看計算方式
 * @param orderSources 全部訂單來源
 * @param collator 訂單來源名稱的排序規則
 * @return 訂單來源名稱，依名稱排序；計算方式沒有改變，或沒有訂單來源引用這個項目時是空清單
 */
public fun FeeItemInfo.orderSourcesBlockingCalculationChange(
    edited: FeeItemInfo,
    orderSources: List<OrderSourceInfo>,
    collator: NameCollator,
): List<String> {
    if (calculation == edited.calculation) return emptyList()
    val key = nameKey(name)
    return orderSources
        .filter { it.references(key) }
        .map { it.name }
        .sortedWith(LookupNameOrdering(collator))
}

/**
 * 找出擋住把這個費用項目改名併入 [existing] 的訂單來源
 *
 * 先檢查這個項目的計算方式是否被引用鎖住；沒有的話，送出的計算方式和 [existing] 不同時，
 * 引用任一邊的訂單來源都會擋住合併，這時同名的訂單來源只列一次
 *
 * @param edited 表單送出的值，名稱是 [existing] 的名稱
 * @param existing 已使用新名稱的費用項目，合併時併入它
 * @param orderSources 全部訂單來源
 * @param collator 訂單來源名稱的排序規則
 * @return 訂單來源名稱，依名稱排序；空清單代表可以合併
 */
public fun FeeItemInfo.mergeBlockers(
    edited: FeeItemInfo,
    existing: FeeItemInfo,
    orderSources: List<OrderSourceInfo>,
    collator: NameCollator,
): List<String> {
    val lockedByRenamed = orderSourcesBlockingCalculationChange(edited, orderSources, collator)
    if (lockedByRenamed.isNotEmpty()) return lockedByRenamed
    if (edited.calculation == existing.calculation) return emptyList()

    val keys = listOf(nameKey(name), nameKey(existing.name))
    return orderSources
        .filter { source -> keys.any { source.references(it) } }
        .map { it.name }
        .distinctBy(::nameKey)
        .sortedWith(LookupNameOrdering(collator))
}

/**
 * 判斷訂單來源是否引用費用項目，自身的費用與各付款方式的費用都算
 *
 * @param feeItemKey 費用項目名稱的 [nameKey]
 * @return 有引用時為 `true`
 */
private fun OrderSourceInfo.references(feeItemKey: String): Boolean =
    fees.any { nameKey(it.feeItemName) == feeItemKey } ||
        acceptedPaymentMethods.any { accepted -> accepted.fees.any { nameKey(it.feeItemName) == feeItemKey } }

/** 費用項目的值不合法的原因 */
public enum class FeeItemViolation {

    /** 名稱去掉頭尾空白後是空的 */
    EMPTY_NAME,

    /** 比例不在 0 到 1 之間 */
    RATE_OUT_OF_RANGE,

    /** 固定金額是負數 */
    NEGATIVE_FIXED_AMOUNT,
}

/** 費用項目的寫入被業務規則拒絕的原因；被拒時不寫入任何資料 */
public sealed interface FeeItemRejection {

    /**
     * 費用項目的值不合法
     *
     * @property violation 違反的規則
     */
    public data class InvalidValue(val violation: FeeItemViolation) : FeeItemRejection

    /** 名稱已被另一個費用項目使用；新增時一律拒絕，編輯時只有選擇 [FeeItemCollisionPolicy.REFUSE] 才拒絕 */
    public data object NameAlreadyUsed : FeeItemRejection

    /**
     * 修改或合併會改變被訂單來源引用的計算方式
     *
     * @property referencingOrderSources 引用相關費用項目的訂單來源名稱，依名稱排序
     */
    public data class CalculationLocked(val referencingOrderSources: List<String>) : FeeItemRejection
}

/** 編輯費用項目時，新名稱和另一個費用項目撞名的處理方式 */
public enum class FeeItemCollisionPolicy {

    /** 拒絕寫入 */
    REFUSE,

    /** 併入既有的項目，保留既有項目的設定 */
    MERGE_KEEPING_EXISTING,

    /** 併入既有的項目，改用編輯後的設定 */
    MERGE_USING_EDITED,
}
