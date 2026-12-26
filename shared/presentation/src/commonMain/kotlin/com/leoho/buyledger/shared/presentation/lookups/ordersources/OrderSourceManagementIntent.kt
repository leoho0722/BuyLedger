package com.leoho.buyledger.shared.presentation.lookups.ordersources

import com.leoho.buyledger.shared.data.LookupCatalogReadResult

/** 訂單來源管理畫面處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface OrderSourceManagementIntent {

    /** 使用者要求重新讀取 */
    public data object RetryRequested : OrderSourceManagementIntent

    /** 使用者點選新增，開啟新增表單 */
    public data object AddButtonTapped : OrderSourceManagementIntent

    /**
     * 使用者點選編輯，讀取目前的內容後開啟編輯表單
     *
     * @property name 訂單來源名稱
     */
    public data class EditButtonTapped(val name: String) : OrderSourceManagementIntent

    /**
     * 使用者要求刪除，開啟刪除確認
     *
     * @property name 訂單來源名稱
     */
    public data class DeleteButtonTapped(val name: String) : OrderSourceManagementIntent

    /** 使用者確認刪除 */
    public data object DeletionConfirmed : OrderSourceManagementIntent

    /** 使用者取消刪除 */
    public data object DeletionCancelled : OrderSourceManagementIntent

    /** 使用者關閉失敗通知 */
    public data object NoticeDismissed : OrderSourceManagementIntent

    /**
     * 使用者修改新增或編輯表單的名稱
     *
     * @property name 輸入欄目前的文字
     */
    public data class NameChanged(val name: String) : OrderSourceManagementIntent

    /** 使用者加入一筆自身費用，帶入排序最前的可用費用項目 */
    public data object FeeAddTapped : OrderSourceManagementIntent

    /**
     * 使用者刪除一筆自身費用
     *
     * @property feeItemName 費用項目名稱
     */
    public data class FeeRemoved(val feeItemName: String) : OrderSourceManagementIntent

    /**
     * 使用者改選自身費用的費用項目，數值換成新項目的預設值
     *
     * @property previous 原本的費用項目名稱
     * @property selected 改選的費用項目名稱
     */
    public data class FeeItemSelected(val previous: String, val selected: String) : OrderSourceManagementIntent

    /**
     * 使用者修改自身費用的數值
     *
     * @property feeItemName 費用項目名稱
     * @property value 十進位字串，比例是百分比，固定金額是新台幣金額；讀不懂時忽略，不當成 0
     */
    public data class FeeValueChanged(val feeItemName: String, val value: String) : OrderSourceManagementIntent

    /** 使用者加入一個接受的付款方式，帶入排序最前的可用付款方式 */
    public data object PaymentMethodAddTapped : OrderSourceManagementIntent

    /**
     * 使用者移除一個接受的付款方式與它的費用
     *
     * @property paymentMethodName 付款方式名稱
     */
    public data class PaymentMethodRemoved(val paymentMethodName: String) : OrderSourceManagementIntent

    /**
     * 使用者改選接受的付款方式，底下的費用不變
     *
     * @property previous 原本的付款方式名稱
     * @property selected 改選的付款方式名稱
     */
    public data class PaymentMethodSelected(val previous: String, val selected: String) : OrderSourceManagementIntent

    /**
     * 使用者在付款方式底下加入一筆費用
     *
     * @property paymentMethodName 付款方式名稱
     */
    public data class PaymentFeeAddTapped(val paymentMethodName: String) : OrderSourceManagementIntent

    /**
     * 使用者刪除付款方式底下的一筆費用
     *
     * @property paymentMethodName 付款方式名稱
     * @property feeItemName 費用項目名稱
     */
    public data class PaymentFeeRemoved(val paymentMethodName: String, val feeItemName: String) :
        OrderSourceManagementIntent

    /**
     * 使用者改選付款方式底下那一筆費用的費用項目
     *
     * @property paymentMethodName 付款方式名稱
     * @property previous 原本的費用項目名稱
     * @property selected 改選的費用項目名稱
     */
    public data class PaymentFeeItemSelected(
        val paymentMethodName: String,
        val previous: String,
        val selected: String,
    ) : OrderSourceManagementIntent

    /**
     * 使用者修改付款方式底下費用的數值
     *
     * @property paymentMethodName 付款方式名稱
     * @property feeItemName 費用項目名稱
     * @property value 十進位字串，比例是百分比，固定金額是新台幣金額；讀不懂時忽略，不當成 0
     */
    public data class PaymentFeeValueChanged(
        val paymentMethodName: String,
        val feeItemName: String,
        val value: String,
    ) : OrderSourceManagementIntent

    /** 使用者點選儲存或新增 */
    public data object SaveButtonTapped : OrderSourceManagementIntent

    /** 使用者點選取消或用手勢關閉表單 */
    public data object CancelButtonTapped : OrderSourceManagementIntent

    /** 使用者確認捨棄變更 */
    public data object DiscardConfirmed : OrderSourceManagementIntent

    /** 使用者選擇繼續編輯 */
    public data object DiscardCancelled : OrderSourceManagementIntent

    /** 使用者確認併入同名的訂單來源 */
    public data object MergeConfirmed : OrderSourceManagementIntent

    /** 使用者取消合併，回到表單 */
    public data object MergeCancelled : OrderSourceManagementIntent

    /** 衝突後使用者要求載入最新內容，表單的輸入會被取代 */
    public data object LatestContentRequested : OrderSourceManagementIntent
}

/** 開始訂閱主檔，Store 建立後立刻送出一次 */
internal data object Started : OrderSourceManagementIntent

/**
 * 主檔讀取完成
 *
 * @property result 讀到的主檔與讀取失敗的種類
 */
internal data class CatalogReceived(val result: LookupCatalogReadResult) : OrderSourceManagementIntent

/** 主檔讀取失敗 */
internal data object CatalogLoadFailed : OrderSourceManagementIntent

/**
 * 開啟編輯表單需要的主檔讀取完成
 *
 * @property name 要編輯的訂單來源名稱
 * @property result 讀到的主檔與讀取失敗的種類
 */
internal data class EditCatalogReceived(val name: String, val result: LookupCatalogReadResult) :
    OrderSourceManagementIntent

/** 開啟編輯表單需要的主檔讀取失敗 */
internal data object EditLoadFailed : OrderSourceManagementIntent

/**
 * 載入最新內容需要的主檔讀取完成
 *
 * @property name 表單編輯前的名稱
 * @property result 讀到的主檔與讀取失敗的種類
 */
internal data class LatestCatalogReceived(val name: String, val result: LookupCatalogReadResult) :
    OrderSourceManagementIntent

/**
 * 載入最新內容需要的主檔讀取失敗
 *
 * @property name 表單編輯前的名稱
 */
internal data class LatestLoadFailed(val name: String) : OrderSourceManagementIntent

/** 表單的內容已經寫入 */
internal data object SaveSucceeded : OrderSourceManagementIntent

/** 表單的內容寫入失敗 */
internal data object SaveFailed : OrderSourceManagementIntent

/**
 * 寫入被業務規則拒絕
 *
 * @property rejection 拒絕的原因
 */
internal data class SaveRejected(val rejection: OrderSourceFormRejection) : OrderSourceManagementIntent

/**
 * 儲存的訂單來源和開啟表單時不一樣，沒有寫入
 *
 * @property isRemoved 訂單來源是否已經刪除
 */
internal data class SaveConflicted(val isRemoved: Boolean) : OrderSourceManagementIntent

/** 刪除已經寫入 */
internal data object DeletionSucceeded : OrderSourceManagementIntent

/** 刪除失敗 */
internal data object DeletionFailed : OrderSourceManagementIntent
