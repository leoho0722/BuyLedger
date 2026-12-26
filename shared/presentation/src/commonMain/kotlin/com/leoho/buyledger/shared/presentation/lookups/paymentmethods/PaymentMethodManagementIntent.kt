package com.leoho.buyledger.shared.presentation.lookups.paymentmethods

import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem

/** 付款方式管理畫面處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface PaymentMethodManagementIntent {

    /** 讀取失敗後使用者要求重試 */
    public data object RetryRequested : PaymentMethodManagementIntent

    /** 使用者要求新增付款方式 */
    public data object AddTapped : PaymentMethodManagementIntent

    /**
     * 使用者要求編輯付款方式
     *
     * @property name 要編輯的付款方式
     */
    public data class EditTapped(val name: String) : PaymentMethodManagementIntent

    /**
     * 表單的名稱輸入改變
     *
     * @property name 輸入框目前的文字
     */
    public data class NameChanged(val name: String) : PaymentMethodManagementIntent

    /**
     * 表單的無卡開關改變
     *
     * @property isOn 開關是否開啟
     */
    public data class CardlessChanged(val isOn: Boolean) : PaymentMethodManagementIntent

    /**
     * 表單的銀行匯款開關改變
     *
     * @property isOn 開關是否開啟
     */
    public data class BankTransferChanged(val isOn: Boolean) : PaymentMethodManagementIntent

    /** 使用者送出表單 */
    public data object SaveTapped : PaymentMethodManagementIntent

    /** 使用者按下取消，或以手勢關閉表單的 sheet */
    public data object CancelTapped : PaymentMethodManagementIntent

    /** 使用者確認捨棄表單的輸入 */
    public data object DiscardConfirmed : PaymentMethodManagementIntent

    /** 使用者在捨棄確認選擇繼續編輯 */
    public data object DiscardCancelled : PaymentMethodManagementIntent

    /** 衝突後使用者要求載入最新內容，會捨棄目前的輸入 */
    public data object LoadLatestTapped : PaymentMethodManagementIntent

    /** 使用者確認回溯更正 */
    public data object CorrectionConfirmed : PaymentMethodManagementIntent

    /** 使用者取消回溯更正 */
    public data object CorrectionCancelled : PaymentMethodManagementIntent

    /**
     * 使用者要求刪除付款方式
     *
     * @property name 要刪除的付款方式
     */
    public data class DeleteTapped(val name: String) : PaymentMethodManagementIntent

    /** 使用者確認刪除 */
    public data object DeleteConfirmed : PaymentMethodManagementIntent

    /** 使用者取消刪除 */
    public data object DeleteCancelled : PaymentMethodManagementIntent

    /** 使用者關閉失敗通知 */
    public data object NoticeDismissed : PaymentMethodManagementIntent
}

/** 開始讀取主檔，Store 建立後立刻送出一次 */
internal data object Started : PaymentMethodManagementIntent

/**
 * 帳本查詢讀到主檔
 *
 * @property result 讀到的主檔與失敗的種類
 */
internal data class CatalogReceived(val result: LookupCatalogReadResult) : PaymentMethodManagementIntent

/** 整次讀取失敗 */
internal data object CatalogLoadFailed : PaymentMethodManagementIntent

/**
 * 開啟編輯表單用的主檔讀到了
 *
 * @property name 要編輯的付款方式
 * @property result 讀到的主檔與失敗的種類
 */
internal data class FormLoaded(val name: String, val result: LookupCatalogReadResult) : PaymentMethodManagementIntent

/** 開啟編輯表單用的讀取發生未預期的錯誤 */
internal data object FormLoadFailed : PaymentMethodManagementIntent

/**
 * 衝突後的最新主檔讀到了
 *
 * @property result 讀到的主檔與失敗的種類
 */
internal data class LatestLoaded(val result: LookupCatalogReadResult) : PaymentMethodManagementIntent

/** 衝突後的讀取發生未預期的錯誤 */
internal data object LatestLoadFailed : PaymentMethodManagementIntent

/** 表單的寫入完成 */
internal data object SaveSucceeded : PaymentMethodManagementIntent

/**
 * 表單的寫入沒有完成
 *
 * @property problem 沒有完成的原因
 */
internal data class SaveFailed(val problem: LookupFormProblem) : PaymentMethodManagementIntent

/**
 * 送出的編輯要先確認，還沒有寫入
 *
 * @property affectedOrderCount 要重新計算的訂單筆數
 */
internal data class CorrectionRequired(val affectedOrderCount: Int) : PaymentMethodManagementIntent

/** 刪除完成 */
internal data object DeleteSucceeded : PaymentMethodManagementIntent

/** 刪除失敗 */
internal data object DeleteFailed : PaymentMethodManagementIntent
