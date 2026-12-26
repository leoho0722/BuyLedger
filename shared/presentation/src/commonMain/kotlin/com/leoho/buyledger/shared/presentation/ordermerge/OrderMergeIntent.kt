package com.leoho.buyledger.shared.presentation.ordermerge

import com.leoho.buyledger.shared.coremodel.LedgerOrder

/** 合併訂單畫面處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface OrderMergeIntent {

    /**
     * 使用者修改搜尋文字
     *
     * @property text 搜尋框的完整內容
     */
    public data class SearchTextChanged(val text: String) : OrderMergeIntent

    /**
     * 使用者點選一筆候選訂單
     *
     * @property orderId 候選訂單編號
     */
    public data class CandidateTapped(val orderId: String) : OrderMergeIntent

    /**
     * 使用者切換一張照片是否保留
     *
     * @property index 照片在 [OrderMergeStep.SelectPhotos.photos] 的位置
     */
    public data class PhotoToggled(val index: Int) : OrderMergeIntent

    /** 使用者在挑選照片的步驟按下繼續 */
    public data object PhotoSelectionConfirmed : OrderMergeIntent

    /** 使用者由挑選照片返回候選清單 */
    public data object BackToCandidatesTapped : OrderMergeIntent

    /** 使用者取消合併，包含以手勢關閉畫面 */
    public data object CancelTapped : OrderMergeIntent

    /** 使用者看完說明 */
    public data object NoticeDismissed : OrderMergeIntent

    /** 讀取訂單失敗後使用者要求重試 */
    public data object RetryRequested : OrderMergeIntent
}

/** 開始讀取訂單，Store 建立後立刻送出一次 */
internal data object Started : OrderMergeIntent

/**
 * 帳本查詢讀到訂單
 *
 * @property orders 全部訂單
 */
internal data class OrdersReceived(val orders: List<LedgerOrder>) : OrderMergeIntent

/**
 * 候選列建立完成
 *
 * @property board 全部候選列
 */
internal data class CandidatesBuilt(val board: OrderMergeBoard) : OrderMergeIntent

/** 讀取訂單或建立候選列失敗 */
internal data object OrdersLoadFailed : OrderMergeIntent

/**
 * 讀到可以合併的兩筆來源
 *
 * @property sources 副訂單的編號與兩筆訂單的照片
 */
internal data class SourcesLoaded(val sources: OrderMergeSources) : OrderMergeIntent

/** 讀取來源訂單失敗 */
internal data object SourcesLoadFailed : OrderMergeIntent

/** 讀到的來源已經刪除或不能再合併 */
internal data object SourcesChanged : OrderMergeIntent
