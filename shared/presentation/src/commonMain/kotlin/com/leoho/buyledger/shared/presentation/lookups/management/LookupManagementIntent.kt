package com.leoho.buyledger.shared.presentation.lookups.management

import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem

/** 類別與對帳狀態管理畫面處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface LookupManagementIntent {

    /** 讀取失敗後使用者要求重試 */
    public data object RetryRequested : LookupManagementIntent

    /** 使用者要求新增項目 */
    public data object AddTapped : LookupManagementIntent

    /**
     * 使用者要求改名
     *
     * @property name 要改名的項目
     */
    public data class RenameTapped(val name: String) : LookupManagementIntent

    /**
     * 表單的名稱輸入改變
     *
     * @property name 輸入框目前的文字
     */
    public data class NameChanged(val name: String) : LookupManagementIntent

    /** 使用者送出表單 */
    public data object SaveTapped : LookupManagementIntent

    /** 使用者按下取消，或以手勢關閉表單的 sheet */
    public data object CancelTapped : LookupManagementIntent

    /** 使用者確認捨棄表單的輸入 */
    public data object DiscardConfirmed : LookupManagementIntent

    /** 使用者在捨棄確認選擇繼續編輯 */
    public data object DiscardCancelled : LookupManagementIntent

    /**
     * 使用者要求刪除項目
     *
     * @property name 要刪除的項目
     */
    public data class DeleteTapped(val name: String) : LookupManagementIntent

    /** 使用者確認刪除 */
    public data object DeleteConfirmed : LookupManagementIntent

    /** 使用者取消刪除 */
    public data object DeleteCancelled : LookupManagementIntent

    /** 使用者關閉失敗通知 */
    public data object NoticeDismissed : LookupManagementIntent
}

/** 開始讀取主檔，Store 建立後立刻送出一次 */
internal data object Started : LookupManagementIntent

/**
 * 帳本查詢讀到主檔
 *
 * @property result 讀到的主檔與失敗的種類
 */
internal data class CatalogReceived(val result: LookupCatalogReadResult) : LookupManagementIntent

/** 整次讀取失敗 */
internal data object CatalogLoadFailed : LookupManagementIntent

/** 表單的寫入完成 */
internal data object SaveSucceeded : LookupManagementIntent

/**
 * 表單的寫入沒有完成
 *
 * @property problem 沒有完成的原因
 */
internal data class SaveFailed(val problem: LookupFormProblem) : LookupManagementIntent

/** 刪除完成 */
internal data object DeleteSucceeded : LookupManagementIntent

/** 刪除失敗 */
internal data object DeleteFailed : LookupManagementIntent
