package com.leoho.buyledger.shared.presentation.lookups.feeitems

import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.data.LookupCatalogReadResult

/** 費用項目管理畫面處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface FeeItemManagementIntent {

    /** 使用者要求重新讀取 */
    public data object RetryRequested : FeeItemManagementIntent

    /** 使用者點選新增，開啟新增表單 */
    public data object AddButtonTapped : FeeItemManagementIntent

    /**
     * 使用者點選編輯，讀取目前的內容後開啟編輯表單
     *
     * @property name 費用項目名稱
     */
    public data class EditButtonTapped(val name: String) : FeeItemManagementIntent

    /**
     * 使用者要求刪除，開啟刪除確認
     *
     * @property name 費用項目名稱
     */
    public data class DeleteButtonTapped(val name: String) : FeeItemManagementIntent

    /** 使用者確認刪除 */
    public data object DeletionConfirmed : FeeItemManagementIntent

    /** 使用者取消刪除 */
    public data object DeletionCancelled : FeeItemManagementIntent

    /** 使用者關閉失敗通知 */
    public data object NoticeDismissed : FeeItemManagementIntent

    /**
     * 使用者修改表單的名稱
     *
     * @property name 輸入欄目前的文字
     */
    public data class NameChanged(val name: String) : FeeItemManagementIntent

    /**
     * 使用者選定計算方式；輸入的數值不變，只改單位
     *
     * @property calculation 計算方式
     */
    public data class CalculationSelected(val calculation: FeeCalculation) : FeeItemManagementIntent

    /**
     * 使用者選定比例基準
     *
     * @property rateBase 比例基準
     */
    public data class RateBaseSelected(val rateBase: FeeRateBase) : FeeItemManagementIntent

    /**
     * 使用者選定尾數處理
     *
     * @property rounding 尾數處理
     */
    public data class RoundingSelected(val rounding: FeeRounding) : FeeItemManagementIntent

    /**
     * 使用者修改預設值
     *
     * @property value 十進位字串，比例是百分比，固定金額是新台幣金額；讀不懂時忽略，不當成 0
     */
    public data class ValueChanged(val value: String) : FeeItemManagementIntent

    /**
     * 使用者切換新訂單自動帶入
     *
     * @property isOn 是否自動帶入
     */
    public data class AppliesToNewOrdersChanged(val isOn: Boolean) : FeeItemManagementIntent

    /** 使用者點選儲存或新增 */
    public data object SaveButtonTapped : FeeItemManagementIntent

    /** 使用者點選取消或用手勢關閉表單 */
    public data object CancelButtonTapped : FeeItemManagementIntent

    /** 使用者確認捨棄變更 */
    public data object DiscardConfirmed : FeeItemManagementIntent

    /** 使用者選擇繼續編輯 */
    public data object DiscardCancelled : FeeItemManagementIntent

    /** 使用者選擇併入同名的費用項目，保留既有項目的設定 */
    public data object MergeKeepingExistingConfirmed : FeeItemManagementIntent

    /** 使用者選擇併入同名的費用項目，改用表單的設定 */
    public data object MergeUsingEditedConfirmed : FeeItemManagementIntent

    /** 使用者取消合併，回到表單 */
    public data object MergeCancelled : FeeItemManagementIntent

    /** 衝突後使用者要求載入最新內容，表單的輸入會被取代 */
    public data object LatestContentRequested : FeeItemManagementIntent
}

/** 開始訂閱主檔，Store 建立後立刻送出一次 */
internal data object Started : FeeItemManagementIntent

/**
 * 主檔讀取完成
 *
 * @property result 讀到的主檔與讀取失敗的種類
 */
internal data class CatalogReceived(val result: LookupCatalogReadResult) : FeeItemManagementIntent

/** 主檔讀取失敗 */
internal data object CatalogLoadFailed : FeeItemManagementIntent

/**
 * 開啟編輯表單需要的主檔讀取完成
 *
 * @property name 要編輯的費用項目名稱
 * @property result 讀到的主檔與讀取失敗的種類
 */
internal data class EditCatalogReceived(val name: String, val result: LookupCatalogReadResult) :
    FeeItemManagementIntent

/** 開啟編輯表單需要的主檔讀取失敗 */
internal data object EditLoadFailed : FeeItemManagementIntent

/**
 * 載入最新內容需要的主檔讀取完成
 *
 * @property name 表單編輯前的名稱
 * @property result 讀到的主檔與讀取失敗的種類
 */
internal data class LatestCatalogReceived(val name: String, val result: LookupCatalogReadResult) :
    FeeItemManagementIntent

/**
 * 載入最新內容需要的主檔讀取失敗
 *
 * @property name 表單編輯前的名稱
 */
internal data class LatestLoadFailed(val name: String) : FeeItemManagementIntent

/** 表單的內容已經寫入 */
internal data object SaveSucceeded : FeeItemManagementIntent

/** 表單的內容寫入失敗 */
internal data object SaveFailed : FeeItemManagementIntent

/**
 * 寫入被業務規則拒絕
 *
 * @property rejection 拒絕的原因
 */
internal data class SaveRejected(val rejection: FeeItemFormRejection) : FeeItemManagementIntent

/**
 * 儲存的費用項目和開啟表單時不一樣，沒有寫入
 *
 * @property isRemoved 費用項目是否已經刪除
 */
internal data class SaveConflicted(val isRemoved: Boolean) : FeeItemManagementIntent

/** 刪除已經寫入 */
internal data object DeletionSucceeded : FeeItemManagementIntent

/** 刪除失敗 */
internal data object DeletionFailed : FeeItemManagementIntent
