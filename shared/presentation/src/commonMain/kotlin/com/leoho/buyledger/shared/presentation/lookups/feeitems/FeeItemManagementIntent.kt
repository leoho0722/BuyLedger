package com.leoho.buyledger.shared.presentation.lookups.feeitems

import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem

/** 費用項目管理畫面處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface FeeItemManagementIntent {

    /** 使用者要求重新讀取 */
    public data object RetryRequested : FeeItemManagementIntent

    /** 使用者要求新增，開啟新增表單 */
    public data object AddTapped : FeeItemManagementIntent

    /**
     * 使用者要求編輯，讀取目前的內容後開啟編輯表單
     *
     * @property name 要編輯的費用項目
     */
    public data class EditTapped(val name: String) : FeeItemManagementIntent

    /**
     * 使用者修改表單的名稱
     *
     * @property name 輸入框目前的文字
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

    /** 使用者送出表單 */
    public data object SaveTapped : FeeItemManagementIntent

    /** 使用者按下取消，或以手勢關閉表單的 sheet */
    public data object CancelTapped : FeeItemManagementIntent

    /** 使用者確認捨棄表單的輸入 */
    public data object DiscardConfirmed : FeeItemManagementIntent

    /** 使用者在捨棄確認選擇繼續編輯 */
    public data object DiscardCancelled : FeeItemManagementIntent

    /** 衝突後使用者要求載入最新內容，會捨棄目前的輸入 */
    public data object LoadLatestTapped : FeeItemManagementIntent

    /** 使用者選擇併入同名的費用項目，保留既有項目的設定 */
    public data object MergeKeepingExistingConfirmed : FeeItemManagementIntent

    /** 使用者選擇併入同名的費用項目，改用表單的設定 */
    public data object MergeUsingEditedConfirmed : FeeItemManagementIntent

    /** 使用者取消合併，回到表單 */
    public data object MergeCancelled : FeeItemManagementIntent

    /**
     * 使用者要求刪除，開啟刪除確認
     *
     * @property name 要刪除的費用項目
     */
    public data class DeleteTapped(val name: String) : FeeItemManagementIntent

    /** 使用者確認刪除 */
    public data object DeleteConfirmed : FeeItemManagementIntent

    /** 使用者取消刪除 */
    public data object DeleteCancelled : FeeItemManagementIntent

    /** 使用者關閉失敗通知 */
    public data object NoticeDismissed : FeeItemManagementIntent
}

/** 開始讀取主檔，Store 建立後立刻送出一次 */
internal data object Started : FeeItemManagementIntent

/**
 * 主檔查詢讀到主檔
 *
 * @property result 讀到的主檔與讀取失敗的種類
 */
internal data class CatalogReceived(val result: LookupCatalogReadResult) : FeeItemManagementIntent

/** 主檔查詢整次讀取失敗 */
internal data object CatalogLoadFailed : FeeItemManagementIntent

/**
 * 讀到開啟編輯表單需要的主檔
 *
 * @property name 要編輯的費用項目
 * @property result 讀到的主檔與讀取失敗的種類
 */
internal data class EditCatalogReceived(val name: String, val result: LookupCatalogReadResult) : FeeItemManagementIntent

/** 開啟編輯表單需要的主檔讀取失敗 */
internal data object EditLoadFailed : FeeItemManagementIntent

/**
 * 衝突後讀到最新的主檔
 *
 * @property name 表單編輯前的名稱
 * @property result 讀到的主檔與讀取失敗的種類
 */
internal data class LatestCatalogReceived(val name: String, val result: LookupCatalogReadResult) :
    FeeItemManagementIntent

/**
 * 衝突後讀取最新的主檔失敗
 *
 * @property name 表單編輯前的名稱
 */
internal data class LatestLoadFailed(val name: String) : FeeItemManagementIntent

/** 表單的寫入完成 */
internal data object SaveSucceeded : FeeItemManagementIntent

/**
 * 表單的寫入沒有完成
 *
 * @property problem 沒有完成的原因
 */
internal data class SaveFailed(val problem: LookupFormProblem) : FeeItemManagementIntent

/**
 * 表單的寫入被業務規則拒絕
 *
 * @property rejection 拒絕的原因
 */
internal data class SaveRejected(val rejection: FeeItemFormRejection) : FeeItemManagementIntent

/** 刪除完成 */
internal data object DeleteSucceeded : FeeItemManagementIntent

/** 刪除失敗 */
internal data object DeleteFailed : FeeItemManagementIntent
