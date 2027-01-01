package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.domain.selectableStatuses
import com.leoho.buyledger.shared.presentation.OrderStatusOption
import com.leoho.buyledger.shared.presentation.toOptions

/**
 * 訂單清單的狀態
 *
 * 篩選條件改變時只重新挑選 [rows] 與 [sections]，列物件不重建
 *
 * @property searchText 搜尋框的文字
 * @property statusFilter 只列出的狀態；`null` 代表全部
 * @property datePeriod 只列出的日期區間
 * @property selectedCategories 只列出的類別，訂單有任一個就符合；空集合代表全部
 * @property selectedPaymentMethod 只列出的付款方式；`null` 代表全部
 * @property loadState 讀取訂單的進度
 * @property rows 符合篩選的列，依帳本的順序 (日期由新到舊)
 * @property sections 和 [rows] 相同的列依日期分組，由新到舊
 * @property rowsGeneration 列物件重建時改變；相同時同一筆訂單是同一個列物件，平台可以沿用轉換好的列
 * @property timeZoneId 日期分組採用的時區識別碼，照平台的寫法；還沒讀到訂單時為 `null`
 * @property options 篩選可以選的內容
 * @property isSelecting 是否在多選模式
 * @property selectedOrderIds 勾選的訂單編號，包含目前被篩掉的
 * @property isAllSelected 列出的訂單是否全部勾選；沒有列出任何訂單時為 `false`
 * @property filterSheet 篩選面板；沒有開啟時為 `null`
 * @property categoryPicker 類別選擇器；沒有開啟時為 `null`
 * @property deleteConfirmation 等待使用者確認刪除的訂單；沒有時為 `null`
 * @property notice 要告知使用者的事；沒有時為 `null`。畫面上有其他表單時，平台等表單關閉再顯示
 * @property isAISummaryDisabledAlertShown 是否提示 AI 摘要還沒啟用
 * @property inputs 推導畫面內容用的原始資料與進行中的工作，不給平台讀
 */
@ConsistentCopyVisibility
public data class OrderListState internal constructor(
    val searchText: String = "",
    val statusFilter: OrderStatus? = null,
    val datePeriod: OrderListDatePeriod = OrderListDatePeriod.ALL,
    val selectedCategories: Set<String> = emptySet(),
    val selectedPaymentMethod: String? = null,
    val loadState: OrderListLoadState = OrderListLoadState.LOADING,
    val rows: List<OrderListRow> = emptyList(),
    val sections: List<OrderListSection> = emptyList(),
    val rowsGeneration: Long = 0,
    val timeZoneId: String? = null,
    val options: OrderListFilterOptions = OrderListFilterOptions(),
    val isSelecting: Boolean = false,
    val selectedOrderIds: Set<String> = emptySet(),
    val isAllSelected: Boolean = false,
    val filterSheet: OrderListFilterSheet? = null,
    val categoryPicker: OrderListCategoryPicker? = null,
    val deleteConfirmation: OrderListDeleteConfirmation? = null,
    val notice: OrderListNotice? = null,
    val isAISummaryDisabledAlertShown: Boolean = false,
    internal val inputs: OrderListInputs = OrderListInputs(),
) {

    /**
     * 建立只有畫面內容的狀態，供平台的預覽與測試使用
     *
     * @param searchText 搜尋框的文字
     * @param statusFilter 只列出的狀態
     * @param datePeriod 只列出的日期區間
     * @param selectedCategories 只列出的類別
     * @param selectedPaymentMethod 只列出的付款方式
     * @param loadState 讀取訂單的進度
     * @param rows 符合篩選的列
     * @param sections 依日期分組的列
     * @param timeZoneId 日期分組採用的時區識別碼
     * @param options 篩選可以選的內容
     * @param isSelecting 是否在多選模式
     * @param selectedOrderIds 勾選的訂單編號
     * @param isAllSelected 列出的訂單是否全部勾選
     * @param filterSheet 篩選面板
     * @param categoryPicker 類別選擇器
     * @param deleteConfirmation 等待使用者確認刪除的訂單
     * @param notice 要告知使用者的事
     * @param isAISummaryDisabledAlertShown 是否提示 AI 摘要還沒啟用
     * @param isFilterResultPending 條件已經改變，但列還沒跟上帳本
     */
    public constructor(
        searchText: String,
        statusFilter: OrderStatus?,
        datePeriod: OrderListDatePeriod,
        selectedCategories: Set<String>,
        selectedPaymentMethod: String?,
        loadState: OrderListLoadState,
        rows: List<OrderListRow>,
        sections: List<OrderListSection>,
        timeZoneId: String?,
        options: OrderListFilterOptions,
        isSelecting: Boolean,
        selectedOrderIds: Set<String>,
        isAllSelected: Boolean,
        filterSheet: OrderListFilterSheet?,
        categoryPicker: OrderListCategoryPicker?,
        deleteConfirmation: OrderListDeleteConfirmation?,
        notice: OrderListNotice?,
        isAISummaryDisabledAlertShown: Boolean,
        isFilterResultPending: Boolean,
    ) : this(
        searchText = searchText,
        statusFilter = statusFilter,
        datePeriod = datePeriod,
        selectedCategories = selectedCategories,
        selectedPaymentMethod = selectedPaymentMethod,
        loadState = loadState,
        rows = rows,
        sections = sections,
        timeZoneId = timeZoneId,
        options = options,
        isSelecting = isSelecting,
        selectedOrderIds = selectedOrderIds,
        isAllSelected = isAllSelected,
        filterSheet = filterSheet,
        categoryPicker = categoryPicker,
        deleteConfirmation = deleteConfirmation,
        notice = notice,
        isAISummaryDisabledAlertShown = isAISummaryDisabledAlertShown,
        inputs = OrderListInputs(isFilterResultPending = isFilterResultPending),
    )

    /**
     * 條件已經改變，但列還沒跟上帳本
     *
     * 為 `true` 時平台不要依 [rows] 收合詳情，等 [OrderListOutput.FiltersChanged]；整理失敗時回到 `false`，不送出通知
     *
     * 讀取或整理失敗之後再改變條件時不等待，依目前的列判斷
     */
    val isFilterResultPending: Boolean
        get() = inputs.isFilterResultPending

    /** 日期、類別與付款方式是否有任一項不是全部；清除篩選的按鈕只在這時可以按 */
    val hasActiveFilters: Boolean
        get() = datePeriod != OrderListDatePeriod.ALL ||
            selectedCategories.isNotEmpty() ||
            selectedPaymentMethod != null

    /** 狀態篩選可以選的狀態，依畫面順序；「全部」由畫面另外放在最前面 */
    val statusFilterOptions: List<OrderStatusOption>
        get() = OrderStatus.entries.filter { it != OrderStatus.CANCELLED }.toOptions()

    /** 批次改狀態可以選的狀態；已合併只能由合併流程設定 */
    val batchTargetStatuses: List<OrderStatusOption>
        get() = OrderStatus.QUOTING.selectableStatuses().toOptions()
}

/** 讀取訂單的進度 */
public enum class OrderListLoadState {

    /** 第一次讀取或重試中 */
    LOADING,

    /** 還沒有任何內容可以顯示就失敗了 */
    FAILED,

    /** 已經讀到訂單；之後重新讀取失敗時保留內容 */
    LOADED,
}

/**
 * 篩選可以選的內容，來自全部訂單與主檔，和目前的篩選條件無關
 *
 * @property availableCategories 主檔與訂單出現過的類別，依名稱排序
 * @property hasAvailableCategories 是否顯示類別篩選的入口
 * @property availablePaymentMethods 主檔與訂單出現過的付款方式，依名稱排序
 * @property hasOrders 帳本是否有任何訂單；沒有時不能進入多選模式
 */
public data class OrderListFilterOptions(
    val availableCategories: List<String> = emptyList(),
    val hasAvailableCategories: Boolean = false,
    val availablePaymentMethods: List<String> = emptyList(),
    val hasOrders: Boolean = false,
)

/**
 * 等待使用者確認刪除的訂單
 *
 * @property orderId 訂單編號
 * @property customerName 客戶名稱，寫在確認訊息裡
 */
public data class OrderListDeleteConfirmation(val orderId: String, val customerName: String)

/** 訂單清單要告知使用者的事 */
public enum class OrderListNotice {

    /** 不能把狀態直接改成已合併 */
    MERGED_STATUS_REJECTED,

    /** 一筆訂單的狀態沒有改成功 */
    STATUS_UPDATE_FAILED,

    /** 批次改狀態沒有成功 */
    BATCH_STATUS_UPDATE_FAILED,

    /** 訂單沒有刪除成功 */
    DELETE_FAILED,

    /** 訂單已經在別處合併，這次沒有變更 */
    CHANGED_ELSEWHERE,

    /** 要修改的訂單全部已經不存在 */
    NO_LONGER_EXISTS,
}
