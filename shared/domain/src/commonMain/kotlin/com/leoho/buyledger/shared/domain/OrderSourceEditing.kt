package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.nameKey

/**
 * 把引用的費用項目 [oldName] 改名為 [newName]
 *
 * 同一個清單已有 [newName] 時保留它的位置與數值，移除 [oldName]；
 * 自身的費用與付款方式的費用不可以有同一個項目，所以其中一邊已有 [newName] 時，另一邊的 [oldName] 也移除
 *
 * 兩個名稱的 [nameKey] 相同時，引用這個項目的費用會全部被移除，呼叫端要先排除
 *
 * @param oldName 原本的費用項目名稱
 * @param newName 新的費用項目名稱
 * @return 改名後的訂單來源
 */
public fun OrderSourceInfo.renamingFeeItem(oldName: String, newName: String): OrderSourceInfo {
    val newKey = nameKey(newName)
    val isNewNameInOwnFees = fees.includes(newKey)
    val isNewNameInPaymentMethods = acceptedPaymentMethods.any { it.fees.includes(newKey) }
    return copy(
        fees = fees.renaming(oldName, newName, removesOldName = isNewNameInOwnFees || isNewNameInPaymentMethods),
        acceptedPaymentMethods = acceptedPaymentMethods.map { method ->
            val removesOldName = isNewNameInOwnFees || method.fees.includes(newKey)
            method.copy(fees = method.fees.renaming(oldName, newName, removesOldName))
        },
    )
}

/**
 * 移除自身的費用與各付款方式的費用中的費用項目 [name]
 *
 * @param name 費用項目名稱
 * @return 移除後的訂單來源
 */
public fun OrderSourceInfo.removingFeeItem(name: String): OrderSourceInfo {
    val key = nameKey(name)
    return copy(
        fees = fees.removing(key),
        acceptedPaymentMethods = acceptedPaymentMethods.map { it.copy(fees = it.fees.removing(key)) },
    )
}

/**
 * 把接受的付款方式 [oldName] 改名為 [newName]；已接受 [newName] 時保留它的費用，移除 [oldName]
 *
 * 兩個名稱的 [nameKey] 相同時，這個付款方式會被移除，呼叫端要先排除
 *
 * @param oldName 原本的付款方式名稱
 * @param newName 新的付款方式名稱
 * @return 改名後的訂單來源
 */
public fun OrderSourceInfo.renamingPaymentMethod(oldName: String, newName: String): OrderSourceInfo {
    val oldKey = nameKey(oldName)
    val newKey = nameKey(newName)
    if (acceptedPaymentMethods.any { nameKey(it.paymentMethodName) == newKey }) return removingPaymentMethod(oldName)
    return copy(
        acceptedPaymentMethods = acceptedPaymentMethods.map {
            if (nameKey(it.paymentMethodName) == oldKey) it.copy(paymentMethodName = newName) else it
        },
    )
}

/**
 * 移除接受的付款方式 [name]
 *
 * @param name 付款方式名稱
 * @return 移除後的訂單來源
 */
public fun OrderSourceInfo.removingPaymentMethod(name: String): OrderSourceInfo {
    val key = nameKey(name)
    return copy(acceptedPaymentMethods = acceptedPaymentMethods.filter { nameKey(it.paymentMethodName) != key })
}

/**
 * 併入另一個訂單來源 [renamed] 的設定
 *
 * 名稱與已有的設定以這個來源為準，只補上它沒有的，接在原本的後面；
 * 費用項目已設在自身的費用或付款方式的費用時，不再補到另一邊
 *
 * @param renamed 改名後和這個來源撞名的訂單來源
 * @return 併入後的訂單來源
 */
public fun OrderSourceInfo.merging(renamed: OrderSourceInfo): OrderSourceInfo {
    val ownFeeKeys = fees.keys()
    val paymentMethodFeeKeys = acceptedPaymentMethods.flatMap { it.fees }.keys()
    val paymentMethodKeys = acceptedPaymentMethods.map { nameKey(it.paymentMethodName) }.toSet()

    val expandedMethods = acceptedPaymentMethods.map { method ->
        val key = nameKey(method.paymentMethodName)
        val counterpart = renamed.acceptedPaymentMethods.firstOrNull { nameKey(it.paymentMethodName) == key }
        val addedFees = counterpart?.fees.orEmpty().filterNotIn(ownFeeKeys + method.fees.keys())
        method.copy(fees = method.fees + addedFees)
    }
    val addedMethods = renamed.acceptedPaymentMethods
        .filter { nameKey(it.paymentMethodName) !in paymentMethodKeys }
        .map { AcceptedPaymentMethod(it.paymentMethodName, it.fees.filterNotIn(ownFeeKeys)) }
    return copy(
        fees = fees + renamed.fees.filterNotIn(ownFeeKeys + paymentMethodFeeKeys),
        acceptedPaymentMethods = expandedMethods + addedMethods,
    )
}

/**
 * 改名或移除清單中引用 [oldName] 的費用
 *
 * @param oldName 原本的費用項目名稱
 * @param newName 新的費用項目名稱
 * @param removesOldName 是否移除引用 [oldName] 的費用而不改名
 * @return 處理後的費用清單
 */
private fun List<FeeItemValue>.renaming(
    oldName: String,
    newName: String,
    removesOldName: Boolean,
): List<FeeItemValue> {
    val oldKey = nameKey(oldName)
    if (removesOldName) return removing(oldKey)
    return map { if (nameKey(it.feeItemName) == oldKey) it.copy(feeItemName = newName) else it }
}

/**
 * 移除引用指定費用項目的費用
 *
 * @param feeItemKey 費用項目名稱的 [nameKey]
 * @return 其餘的費用，順序不變
 */
private fun List<FeeItemValue>.removing(feeItemKey: String) = filter { nameKey(it.feeItemName) != feeItemKey }

/**
 * 判斷清單是否引用費用項目
 *
 * @param feeItemKey 費用項目名稱的 [nameKey]
 * @return 有引用時為 `true`
 */
private fun List<FeeItemValue>.includes(feeItemKey: String) = any { nameKey(it.feeItemName) == feeItemKey }

/**
 * 排除引用任一指定費用項目的費用
 *
 * @param feeItemKeys 要排除的費用項目名稱的 [nameKey]
 * @return 其餘的費用，順序不變
 */
private fun List<FeeItemValue>.filterNotIn(feeItemKeys: Set<String>) =
    filter { nameKey(it.feeItemName) !in feeItemKeys }

/**
 * 取出清單引用的費用項目
 *
 * @return 費用項目名稱的 [nameKey]
 */
private fun List<FeeItemValue>.keys(): Set<String> = map { nameKey(it.feeItemName) }.toSet()
