package com.leoho.buyledger.shared.presentation.lookups.management

import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem

/** 類別與對帳狀態管理畫面處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface LookupManagementIntent {

    /** 使用者要求重新讀取 */
    public data object RetryRequested : LookupManagementIntent

    /** 使用者要求新增，開啟新增表單 */
    public data object AddTapped : LookupManagementIntent

    /**
     * 使用者要求編輯，開啟編輯表單
     *
     * @property name 要編輯的項目
     */
    public data class EditTapped(val name: String) : LookupManagementIntent

    /**
     * 使用者修改表單的名稱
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
     * 使用者要求刪除，開啟刪除確認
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
 * 主檔查詢讀到主檔
 *
 * @property result 讀到的主檔與讀取失敗的種類
 */
internal data class CatalogReceived(val result: LookupCatalogReadResult) : LookupManagementIntent

/** 主檔查詢整次讀取失敗 */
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
