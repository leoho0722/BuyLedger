package com.leoho.buyledger.shared.presentation.lookups.ordersources

import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem

/** 訂單來源管理畫面處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface OrderSourceManagementIntent {

    /** 使用者要求重新讀取 */
    public data object RetryRequested : OrderSourceManagementIntent

    /** 使用者要求新增，開啟新增表單 */
    public data object AddTapped : OrderSourceManagementIntent

    /**
     * 使用者要求編輯，讀取目前的內容後開啟編輯表單
     *
     * @property name 要編輯的訂單來源
     */
    public data class EditTapped(val name: String) : OrderSourceManagementIntent

    /**
     * 使用者修改表單的名稱
     *
     * @property name 輸入框目前的文字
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

    /** 使用者送出表單 */
    public data object SaveTapped : OrderSourceManagementIntent

    /** 使用者按下取消，或以手勢關閉表單的 sheet */
    public data object CancelTapped : OrderSourceManagementIntent

    /** 使用者確認捨棄表單的輸入 */
    public data object DiscardConfirmed : OrderSourceManagementIntent

    /** 使用者在捨棄確認選擇繼續編輯 */
    public data object DiscardCancelled : OrderSourceManagementIntent

    /** 衝突後使用者要求載入最新內容，會捨棄目前的輸入 */
    public data object LoadLatestTapped : OrderSourceManagementIntent

    /** 使用者確認併入同名的訂單來源 */
    public data object MergeConfirmed : OrderSourceManagementIntent

    /** 使用者取消合併，回到表單 */
    public data object MergeCancelled : OrderSourceManagementIntent

    /**
     * 使用者要求刪除，開啟刪除確認
     *
     * @property name 要刪除的訂單來源
     */
    public data class DeleteTapped(val name: String) : OrderSourceManagementIntent

    /** 使用者確認刪除 */
    public data object DeleteConfirmed : OrderSourceManagementIntent

    /** 使用者取消刪除 */
    public data object DeleteCancelled : OrderSourceManagementIntent

    /** 使用者關閉失敗通知 */
    public data object NoticeDismissed : OrderSourceManagementIntent
}

/** 開始讀取主檔，Store 建立後立刻送出一次 */
internal data object Started : OrderSourceManagementIntent

/**
 * 主檔查詢讀到主檔
 *
 * @property result 讀到的主檔與讀取失敗的種類
 */
internal data class CatalogReceived(val result: LookupCatalogReadResult) : OrderSourceManagementIntent

/** 主檔查詢整次讀取失敗 */
internal data object CatalogLoadFailed : OrderSourceManagementIntent

/**
 * 讀到開啟編輯表單需要的主檔
 *
 * @property name 要編輯的訂單來源
 * @property result 讀到的主檔與讀取失敗的種類
 */
internal data class EditCatalogReceived(val name: String, val result: LookupCatalogReadResult) :
    OrderSourceManagementIntent

/** 開啟編輯表單需要的主檔讀取失敗 */
internal data object EditLoadFailed : OrderSourceManagementIntent

/**
 * 衝突後讀到最新的主檔
 *
 * @property name 表單編輯前的名稱
 * @property result 讀到的主檔與讀取失敗的種類
 */
internal data class LatestCatalogReceived(val name: String, val result: LookupCatalogReadResult) :
    OrderSourceManagementIntent

/**
 * 衝突後讀取最新的主檔失敗
 *
 * @property name 表單編輯前的名稱
 */
internal data class LatestLoadFailed(val name: String) : OrderSourceManagementIntent

/** 表單的寫入完成 */
internal data object SaveSucceeded : OrderSourceManagementIntent

/**
 * 表單的寫入沒有完成
 *
 * @property problem 沒有完成的原因
 */
internal data class SaveFailed(val problem: LookupFormProblem) : OrderSourceManagementIntent

/**
 * 表單的寫入被業務規則拒絕
 *
 * @property rejection 拒絕的原因
 */
internal data class SaveRejected(val rejection: OrderSourceFormRejection) : OrderSourceManagementIntent

/** 刪除完成 */
internal data object DeleteSucceeded : OrderSourceManagementIntent

/** 刪除失敗 */
internal data object DeleteFailed : OrderSourceManagementIntent
