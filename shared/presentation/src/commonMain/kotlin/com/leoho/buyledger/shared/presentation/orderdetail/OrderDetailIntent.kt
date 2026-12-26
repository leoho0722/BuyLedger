package com.leoho.buyledger.shared.presentation.orderdetail

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus

/** 訂單詳情處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface OrderDetailIntent {

    /** 讀取失敗後使用者要求重試 */
    public data object RetryRequested : OrderDetailIntent

    /**
     * 使用者在狀態選單選了一個狀態
     *
     * @property status 選取的狀態
     */
    public data class StatusSelected(val status: OrderStatus) : OrderDetailIntent

    /** 使用者要求編輯 */
    public data object EditTapped : OrderDetailIntent

    /** 使用者要求合併 */
    public data object MergeTapped : OrderDetailIntent

    /** 使用者要求刪除，先詢問 */
    public data object DeleteTapped : OrderDetailIntent

    /** 使用者確認刪除 */
    public data object DeletionConfirmed : OrderDetailIntent

    /** 使用者放棄刪除 */
    public data object DeletionDismissed : OrderDetailIntent

    /** 使用者看完說明 */
    public data object NoticeDismissed : OrderDetailIntent
}

/** 開始讀取訂單，Store 建立後立刻送出一次 */
internal data object Started : OrderDetailIntent

/**
 * 帳本查詢讀到訂單
 *
 * @property orders 全部訂單
 */
internal data class OrdersReceived(val orders: List<LedgerOrder>) : OrderDetailIntent

/** 讀取或整理失敗 */
internal data object OrdersLoadFailed : OrderDetailIntent

/**
 * 顯示內容整理完成
 *
 * @property detail 訂單的顯示內容
 */
internal data class DetailBuilt(val detail: OrderDetailData) : OrderDetailIntent

/** 排在寫入之後的讀取確認這筆訂單已經不在 */
internal data object OrderMissingConfirmed : OrderDetailIntent

/**
 * 狀態變更已經儲存
 *
 * @property detail 更新後的顯示內容
 */
internal data class StatusUpdated(val detail: OrderDetailData) : OrderDetailIntent

/**
 * 訂單已經在別處改過，狀態變更沒有儲存
 *
 * @property detail 目前的顯示內容
 */
internal data class StatusConflicted(val detail: OrderDetailData) : OrderDetailIntent

/** 要變更狀態的訂單已經刪除 */
internal data object StatusTargetMissing : OrderDetailIntent

/** 狀態變更寫入失敗 */
internal data object StatusUpdateFailed : OrderDetailIntent

/** 刪除完成 */
internal data object OrderDeleted : OrderDetailIntent

/** 刪除寫入失敗 */
internal data object DeletionFailed : OrderDetailIntent
