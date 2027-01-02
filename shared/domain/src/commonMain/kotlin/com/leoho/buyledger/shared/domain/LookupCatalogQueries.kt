package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.nameKey

/**
 * 取出一種主檔的名稱清單
 *
 * @param kind 主檔種類
 * @return 名稱清單，順序和主檔相同
 */
public fun LookupCatalog.names(kind: LookupKind): List<String> = when (kind) {
    LookupKind.ORDER_SOURCE -> orderSourceNames
    LookupKind.CATEGORY -> categories
    LookupKind.PAYMENT_METHOD -> paymentMethods.map { it.name }
    LookupKind.RECONCILIATION_STATUS -> reconciliationStatuses
}

/**
 * 查詢付款方式 [name] 的分類
 *
 * @param name 付款方式名稱，以 [nameKey] 比對
 * @return 第一筆同名付款方式的分類；沒有這個付款方式時兩種分類都是 `false`
 */
public fun LookupCatalog.paymentMethodFlags(name: String): PaymentMethodFlags {
    val key = nameKey(name)
    return paymentMethods.firstOrNull { nameKey(it.name) == key }?.flags
        ?: PaymentMethodFlags(isCardless = false, isBankTransfer = false)
}
