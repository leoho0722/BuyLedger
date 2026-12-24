package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.LookupManagedKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy

/** 訂單會以名稱引用的四種主檔 */
public enum class LedgerLookupKind {

    /** 訂單來源 */
    ORDER_SOURCE,

    /** 商品類別 */
    CATEGORY,

    /** 付款方式 */
    PAYMENT_METHOD,

    /** 對帳狀態 */
    RECONCILIATION_STATUS,
}

/** 只有名稱、可以直接改名的主檔 */
public enum class LedgerManagedLookupKind {

    /** 商品類別 */
    CATEGORY,

    /** 對帳狀態 */
    RECONCILIATION_STATUS,
}

/** 費用項目的新名稱和另一個費用項目撞名時的處理方式 */
public enum class LedgerFeeItemCollision {

    /** 拒絕寫入 */
    REFUSE,

    /** 併入既有的項目，保留既有項目的設定 */
    MERGE_KEEPING_EXISTING,

    /** 併入既有的項目，改用編輯後的設定 */
    MERGE_USING_EDITED,
}

/** 訂單來源的新名稱和另一個訂單來源撞名時的處理方式 */
public enum class LedgerOrderSourceCollision {

    /** 拒絕寫入 */
    REFUSE,

    /** 併入既有的訂單來源 */
    MERGE,
}

/**
 * 轉成業務規則使用的主檔種類
 *
 * @return 同名的 [LookupKind]
 */
internal fun LedgerLookupKind.toLookupKind(): LookupKind = when (this) {
    LedgerLookupKind.ORDER_SOURCE -> LookupKind.ORDER_SOURCE
    LedgerLookupKind.CATEGORY -> LookupKind.CATEGORY
    LedgerLookupKind.PAYMENT_METHOD -> LookupKind.PAYMENT_METHOD
    LedgerLookupKind.RECONCILIATION_STATUS -> LookupKind.RECONCILIATION_STATUS
}

/**
 * 轉成業務規則使用的可改名主檔種類
 *
 * @return 同名的 [LookupManagedKind]
 */
internal fun LedgerManagedLookupKind.toLookupManagedKind(): LookupManagedKind = when (this) {
    LedgerManagedLookupKind.CATEGORY -> LookupManagedKind.CATEGORY
    LedgerManagedLookupKind.RECONCILIATION_STATUS -> LookupManagedKind.RECONCILIATION_STATUS
}

/**
 * 轉成費用項目的撞名處理規則
 *
 * @return 同名的 [FeeItemCollisionPolicy]
 */
internal fun LedgerFeeItemCollision.toPolicy(): FeeItemCollisionPolicy = when (this) {
    LedgerFeeItemCollision.REFUSE -> FeeItemCollisionPolicy.REFUSE
    LedgerFeeItemCollision.MERGE_KEEPING_EXISTING -> FeeItemCollisionPolicy.MERGE_KEEPING_EXISTING
    LedgerFeeItemCollision.MERGE_USING_EDITED -> FeeItemCollisionPolicy.MERGE_USING_EDITED
}

/**
 * 轉成訂單來源的撞名處理規則
 *
 * @return 同名的 [OrderSourceCollisionPolicy]
 */
internal fun LedgerOrderSourceCollision.toPolicy(): OrderSourceCollisionPolicy = when (this) {
    LedgerOrderSourceCollision.REFUSE -> OrderSourceCollisionPolicy.REFUSE
    LedgerOrderSourceCollision.MERGE -> OrderSourceCollisionPolicy.MERGE
}

/**
 * 轉成交給平台的主檔種類
 *
 * @return 同名的 [LedgerLookupKind]
 */
internal fun LookupKind.toLedgerLookupKind(): LedgerLookupKind = when (this) {
    LookupKind.ORDER_SOURCE -> LedgerLookupKind.ORDER_SOURCE
    LookupKind.CATEGORY -> LedgerLookupKind.CATEGORY
    LookupKind.PAYMENT_METHOD -> LedgerLookupKind.PAYMENT_METHOD
    LookupKind.RECONCILIATION_STATUS -> LedgerLookupKind.RECONCILIATION_STATUS
}

/**
 * 轉成交給平台的可改名主檔種類
 *
 * @return 同名的 [LedgerManagedLookupKind]
 */
internal fun LookupManagedKind.toLedgerManagedLookupKind(): LedgerManagedLookupKind = when (this) {
    LookupManagedKind.CATEGORY -> LedgerManagedLookupKind.CATEGORY
    LookupManagedKind.RECONCILIATION_STATUS -> LedgerManagedLookupKind.RECONCILIATION_STATUS
}

/**
 * 轉成交給平台的費用項目撞名處理方式
 *
 * @return 同名的 [LedgerFeeItemCollision]
 */
internal fun FeeItemCollisionPolicy.toLedgerFeeItemCollision(): LedgerFeeItemCollision = when (this) {
    FeeItemCollisionPolicy.REFUSE -> LedgerFeeItemCollision.REFUSE
    FeeItemCollisionPolicy.MERGE_KEEPING_EXISTING -> LedgerFeeItemCollision.MERGE_KEEPING_EXISTING
    FeeItemCollisionPolicy.MERGE_USING_EDITED -> LedgerFeeItemCollision.MERGE_USING_EDITED
}

/**
 * 轉成交給平台的訂單來源撞名處理方式
 *
 * @return 同名的 [LedgerOrderSourceCollision]
 */
internal fun OrderSourceCollisionPolicy.toLedgerOrderSourceCollision(): LedgerOrderSourceCollision = when (this) {
    OrderSourceCollisionPolicy.REFUSE -> LedgerOrderSourceCollision.REFUSE
    OrderSourceCollisionPolicy.MERGE -> LedgerOrderSourceCollision.MERGE
}
