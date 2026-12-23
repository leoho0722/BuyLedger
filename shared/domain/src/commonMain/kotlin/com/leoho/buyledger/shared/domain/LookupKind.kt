package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.nameKey

/** 訂單會以名稱引用的四種主檔 */
public enum class LookupKind {

    /** 訂單來源 */
    ORDER_SOURCE,

    /** 商品類別 */
    CATEGORY,

    /** 付款方式 */
    PAYMENT_METHOD,

    /** 對帳狀態 */
    RECONCILIATION_STATUS,
    ;

    /** [order] 是否引用這種主檔的 [name] */
    public fun isReferenced(order: LedgerOrder, name: String): Boolean {
        val key = nameKey(name)
        return when (this) {
            ORDER_SOURCE -> nameKey(order.orderSource) == key
            CATEGORY -> order.categories.any { nameKey(it) == key }
            PAYMENT_METHOD -> nameKey(order.paymentMethod) == key
            RECONCILIATION_STATUS -> nameKey(order.reconciliationStatus) == key
        }
    }

    /**
     * 把 [order] 引用的這種主檔名稱改成 [newName]
     *
     * 只有類別比對 [oldName]；其他種類不比對，直接換掉目前的值，呼叫端先以 [isReferenced] 挑出訂單
     */
    public fun renamingReference(order: LedgerOrder, oldName: String, newName: String): LedgerOrder =
        when (this) {
            ORDER_SOURCE -> order.copy(orderSource = newName)
            CATEGORY -> order.renamingCategory(oldName, newName)
            PAYMENT_METHOD -> order.copy(paymentMethod = newName)
            RECONCILIATION_STATUS -> order.copy(reconciliationStatus = newName)
        }
}
