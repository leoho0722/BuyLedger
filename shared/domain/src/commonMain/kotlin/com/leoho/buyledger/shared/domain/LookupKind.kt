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

    /**
     * [order] 是否引用這種主檔的 [name]
     *
     * @param order 要檢查的訂單
     * @param name 主檔名稱，以 [nameKey] 比對
     * @return 有引用時為 `true`
     */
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
     * 只有類別比對 [oldName]；其他種類不比對，直接換掉目前的值，呼叫端要先挑出 [isReferenced] 對 [oldName] 成立的訂單
     *
     * @param order 要改名的訂單
     * @param oldName 原本的名稱，以 [nameKey] 比對，只有類別用到
     * @param newName 新名稱
     * @return 改名後的訂單
     */
    public fun renamingReference(
        order: LedgerOrder,
        oldName: String,
        newName: String,
    ): LedgerOrder = when (this) {
        ORDER_SOURCE -> order.copy(orderSource = newName)
        CATEGORY -> order.renamingCategory(oldName, newName)
        PAYMENT_METHOD -> order.copy(paymentMethod = newName)
        RECONCILIATION_STATUS -> order.copy(reconciliationStatus = newName)
    }
}
