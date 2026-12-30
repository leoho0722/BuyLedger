package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.presentation.statistics.StatisticsLedger

/** 訂單清單處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface OrderListIntent {

    /** 訂單清單出現，包含從其他分頁切換回來 */
    public data object ScreenAppeared : OrderListIntent

    /**
     * 所在的分頁顯示或離開畫面
     *
     * 離開期間收下新的內容但不計算，回到畫面時才以最新的內容計算一次
     *
     * 建立 Store 之後，平台要對不在畫面上的分頁先送一次 `false`，沒有送之前視為在畫面上
     *
     * @property isVisible 分頁是否在畫面上
     */
    public data class TabVisibilityChanged(val isVisible: Boolean) : OrderListIntent

    /** 讀取失敗後使用者要求重試 */
    public data object RetryRequested : OrderListIntent

    /**
     * 搜尋框的文字改變
     *
     * @property text 目前的文字
     */
    public data class SearchTextChanged(val text: String) : OrderListIntent

    /**
     * 使用者選了狀態篩選
     *
     * @property status 要列出的狀態；`null` 代表全部
     */
    public data class StatusFilterSelected(val status: OrderStatus?) : OrderListIntent

    /**
     * 使用者在清單上選了日期區間
     *
     * @property period 日期區間
     */
    public data class DatePeriodSelected(val period: OrderListDatePeriod) : OrderListIntent

    /**
     * 使用者在清單上選了付款方式
     *
     * @property paymentMethod 付款方式名稱；`null` 代表全部
     */
    public data class PaymentMethodSelected(val paymentMethod: String?) : OrderListIntent

    /** 使用者清除日期、類別與付款方式篩選，保留狀態與搜尋 */
    public data object FiltersCleared : OrderListIntent

    /**
     * 從其他功能要求只看一位客戶的訂單
     *
     * @property customerName 客戶名稱
     */
    public data class CustomerOrdersRequested(val customerName: String) : OrderListIntent

    /**
     * 從其他功能要求只看一個類別的訂單
     *
     * @property categoryName 類別名稱
     */
    public data class CategoryOrdersRequested(val categoryName: String) : OrderListIntent

    /** 使用者進入或離開多選模式 */
    public data object SelectionModeToggled : OrderListIntent

    /**
     * 使用者勾選或取消勾選一筆訂單
     *
     * @property orderId 訂單編號
     */
    public data class OrderSelectionToggled(val orderId: String) : OrderListIntent

    /** 使用者勾選目前列出的全部訂單 */
    public data object SelectAllTapped : OrderListIntent

    /** 使用者清空勾選 */
    public data object SelectionCleared : OrderListIntent

    /**
     * 使用者替勾選的訂單選了新狀態
     *
     * @property status 新的狀態
     */
    public data class BatchStatusSelected(val status: OrderStatus) : OrderListIntent

    /**
     * 使用者改一筆訂單的狀態
     *
     * @property orderId 訂單編號
     * @property status 新的狀態
     */
    public data class StatusChangeRequested(val orderId: String, val status: OrderStatus) : OrderListIntent

    /** 使用者點新增訂單 */
    public data object NewOrderTapped : OrderListIntent

    /**
     * 使用者要編輯一筆訂單
     *
     * @property orderId 訂單編號
     */
    public data class EditOrderTapped(val orderId: String) : OrderListIntent

    /**
     * 使用者要從一筆訂單開始合併
     *
     * @property orderId 訂單編號
     */
    public data class MergeOrderTapped(val orderId: String) : OrderListIntent

    /**
     * 使用者要刪除一筆訂單，先詢問確認
     *
     * @property orderId 訂單編號
     */
    public data class DeleteOrderTapped(val orderId: String) : OrderListIntent

    /** 使用者確認刪除 */
    public data object DeleteConfirmed : OrderListIntent

    /** 使用者取消刪除 */
    public data object DeleteCancelled : OrderListIntent

    /** 使用者關閉通知 */
    public data object NoticeDismissed : OrderListIntent

    /** 使用者要產生目前列表的 AI 摘要 */
    public data object AiSummaryTapped : OrderListIntent

    /** 使用者關閉 AI 摘要尚未啟用的提示 */
    public data object AiSummaryAlertDismissed : OrderListIntent

    /** 使用者在提示中選擇前往 AI 摘要設定 */
    public data object AiSettingsTapped : OrderListIntent

    /** 使用者開啟篩選面板 */
    public data object FilterSheetTapped : OrderListIntent

    /**
     * 面板中選了日期區間
     *
     * @property period 日期區間
     */
    public data class SheetDatePeriodSelected(val period: OrderListDatePeriod) : OrderListIntent

    /**
     * 面板中勾選或取消勾選一個類別
     *
     * @property category 類別名稱
     */
    public data class SheetCategoryToggled(val category: String) : OrderListIntent

    /** 面板中改回全部類別 */
    public data object SheetAllCategoriesTapped : OrderListIntent

    /**
     * 面板中展開或收合一組類別；搜尋中沒有作用
     *
     * @property kind 分組的種類
     */
    public data class SheetCategoryGroupToggled(val kind: OrderListCategoryGroupKind) : OrderListIntent

    /**
     * 面板中搜尋類別的文字改變
     *
     * @property text 目前的文字
     */
    public data class SheetSearchChanged(val text: String) : OrderListIntent

    /**
     * 面板中選了付款方式
     *
     * @property paymentMethod 付款方式名稱；`null` 代表全部
     */
    public data class SheetPaymentMethodSelected(val paymentMethod: String?) : OrderListIntent

    /** 面板中把暫存條件全部改回全部 */
    public data object SheetClearTapped : OrderListIntent

    /** 面板中按下套用 */
    public data object SheetApplyTapped : OrderListIntent

    /** 面板中按下取消；有修改時先詢問 */
    public data object SheetCancelTapped : OrderListIntent

    /** 確認捨棄面板中的修改 */
    public data object SheetDiscardConfirmed : OrderListIntent

    /** 選擇繼續編輯面板 */
    public data object SheetDiscardCancelled : OrderListIntent

    /** 平台關閉了面板，暫存內容丟棄 */
    public data object SheetDismissed : OrderListIntent

    /** 使用者開啟類別選擇器 */
    public data object CategoryPickerTapped : OrderListIntent

    /**
     * 選擇器中勾選或取消勾選一個類別
     *
     * @property category 類別名稱
     */
    public data class PickerCategoryToggled(val category: String) : OrderListIntent

    /** 選擇器中改回全部類別 */
    public data object PickerAllCategoriesTapped : OrderListIntent

    /**
     * 選擇器中展開或收合一組類別；搜尋中沒有作用
     *
     * @property kind 分組的種類
     */
    public data class PickerCategoryGroupToggled(val kind: OrderListCategoryGroupKind) : OrderListIntent

    /**
     * 選擇器中搜尋類別的文字改變
     *
     * @property text 目前的文字
     */
    public data class PickerSearchChanged(val text: String) : OrderListIntent

    /** 選擇器中按下完成 */
    public data object PickerDoneTapped : OrderListIntent

    /** 選擇器中按下取消；有修改時先詢問 */
    public data object PickerCancelTapped : OrderListIntent

    /** 確認捨棄選擇器中的修改 */
    public data object PickerDiscardConfirmed : OrderListIntent

    /** 選擇繼續編輯選擇器 */
    public data object PickerDiscardCancelled : OrderListIntent

    /** 平台關閉了選擇器，暫存內容丟棄 */
    public data object PickerDismissed : OrderListIntent
}

/** 開始訂閱帳本與環境事件，Store 建立後立刻送出一次 */
internal data object Started : OrderListIntent

/**
 * 帳本查詢讀到同一個變更序號的訂單與開團
 *
 * @property ledger 讀到的訂單與開團
 * @property isCampaignReadFailed 這次開團是否讀取失敗，失敗時帶著上一次讀到的開團
 */
internal data class LedgerReceived(val ledger: StatisticsLedger, val isCampaignReadFailed: Boolean) : OrderListIntent

/** 讀取訂單失敗，或無法要求重新讀取 */
internal data object LedgerLoadFailed : OrderListIntent

/**
 * 主檔查詢讀到結果
 *
 * @property result 讀到的主檔與失敗的種類
 */
internal data class LookupsReceived(val result: LookupCatalogReadResult) : OrderListIntent

/** 讀取主檔整個失敗 */
internal data object LookupsLoadFailed : OrderListIntent

/** App 回到前景，或系統回報重大時間變更 */
internal data object EnvironmentChanged : OrderListIntent

/**
 * 讀到現在時間與曆法
 *
 * @property moment 之後的日期篩選與分組採用的時間與曆法
 */
internal data class DateContextRead(val moment: OrderListMoment) : OrderListIntent

/** 沒有任何有效的曆法設定 */
internal data object DateContextUnavailable : OrderListIntent

/**
 * 列物件與篩選選項整理完成
 *
 * @property data 整理好的內容
 */
internal data class DataDerived(val data: OrderListData) : OrderListIntent

/** 整理列物件時發生未預期的錯誤 */
internal data object DerivationFailed : OrderListIntent

/**
 * 摘要的提示組好了
 *
 * @property prompt 給模型的內容
 * @property providerId 供應商代碼
 * @property chosenModel 使用者選擇的模型；`null` 代表跟隨預設
 */
internal data class AiSummaryPrepared(
    val prompt: String,
    val providerId: String,
    val chosenModel: String?,
) : OrderListIntent

/** 使用者沒有啟用 AI 摘要 */
internal data object AiSummaryUnavailable : OrderListIntent

/**
 * 狀態寫入結束
 *
 * @property releasedOrderIds 可以再次改狀態的訂單編號
 * @property notice 要告知使用者的事；寫入成功時為 `null`
 * @property removedOrderIds 寫入時發現已經不存在的訂單編號
 */
internal data class StatusWriteFinished(
    val releasedOrderIds: List<String>,
    val notice: OrderListNotice?,
    val removedOrderIds: List<String>,
) : OrderListIntent

/**
 * 訂單已經刪除
 *
 * @property orderId 訂單編號
 */
internal data class OrderDeleted(val orderId: String) : OrderListIntent

/**
 * 訂單沒有刪除成功
 *
 * @property orderId 訂單編號
 */
internal data class OrderDeleteFailed(val orderId: String) : OrderListIntent
