package com.leoho.buyledger.shared.coremodel

import kotlin.experimental.ExperimentalObjCRefinement
import kotlin.native.HiddenFromObjC

/**
 * 訂單目前狀態
 *
 * @property storedValue 寫進資料庫與對照資料的字串
 */
public enum class OrderStatus(override val storedValue: String) : StoredValueEnum {

    /** 正在報價 */
    QUOTING("quoting"),

    /** 客戶已確認 */
    CONFIRMED("confirmed"),

    /** 已完成下單 */
    PURCHASED("purchased"),

    /** 運送中 */
    SHIPPING("shipping"),

    /** 部分到貨 */
    PARTIALLY_ARRIVED("partiallyArrived"),

    /** 已到貨但未交付客戶 */
    ARRIVED("arrived"),

    /** 已交付客戶 */
    DELIVERED("delivered"),

    /** 客戶已取貨 */
    PICKED_UP("pickedUp"),

    /** 已取消 */
    CANCELLED("cancelled"),

    /** 已合併到其他訂單 */
    MERGED("merged"),
    ;

    /** 依用途分組的訂單狀態；列舉的集合交給 Swift 會讓 App 終止，所以不匯出 */
    @OptIn(ExperimentalObjCRefinement::class)
    public companion object {

        /** 已實現的狀態，計入營收與損益 */
        @HiddenFromObjC
        public val realizedStatuses: Set<OrderStatus> =
            setOf(CONFIRMED, PURCHASED, SHIPPING, PARTIALLY_ARRIVED, ARRIVED, DELIVERED, PICKED_UP)

        /** 進行中的狀態，計入總覽的進行中筆數 */
        @HiddenFromObjC
        public val activeStatuses: Set<OrderStatus> =
            setOf(CONFIRMED, PURCHASED, SHIPPING, PARTIALLY_ARRIVED, ARRIVED)

        /** 已到貨的狀態，計入開團的到貨進度 */
        @HiddenFromObjC
        public val deliveryStatuses: Set<OrderStatus> = setOf(ARRIVED, DELIVERED, PICKED_UP)
    }
}
