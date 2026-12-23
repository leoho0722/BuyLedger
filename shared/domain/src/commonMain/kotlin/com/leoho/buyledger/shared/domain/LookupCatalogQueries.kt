package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.nameKey

/** [kind] 目前的名稱清單 */
public fun LookupCatalog.names(kind: LookupKind): List<String> = when (kind) {
    LookupKind.ORDER_SOURCE -> orderSources
    LookupKind.CATEGORY -> categories
    LookupKind.PAYMENT_METHOD -> paymentMethods.map { it.name }
    LookupKind.RECONCILIATION_STATUS -> reconciliationStatuses
}

/** 第一筆名為 [name] 的付款方式的分類；沒有這個付款方式時兩種分類都不是 */
public fun LookupCatalog.paymentMethodFlags(name: String): PaymentMethodFlags {
    val key = nameKey(name)
    return paymentMethods.firstOrNull { nameKey(it.name) == key }?.flags
        ?: PaymentMethodFlags(isCardless = false, isBankTransfer = false)
}
