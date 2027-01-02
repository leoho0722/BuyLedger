package com.leoho.buyledger.shared.presentation.orderlist

/** 類別分組的種類 */
public enum class OrderListCategoryGroupKind {

    /** 進行中開團的訂單用到的類別 */
    ONGOING,

    /** 其他類別 */
    CLOSED,
}

/**
 * 篩選面板與類別選擇器顯示的一組類別
 *
 * @property kind 分組的種類
 * @property visibleCategories 要顯示的類別，收合時是空清單
 * @property displayedCount 這一組符合搜尋的類別數
 * @property selectedCount 這一組勾選的類別數，包含被搜尋或收合藏起來的
 * @property isExpanded 是否展開；搜尋中一律展開
 */
public data class OrderListCategoryGroup(
    val kind: OrderListCategoryGroupKind,
    val visibleCategories: List<String>,
    val displayedCount: Int,
    val selectedCount: Int,
    val isExpanded: Boolean,
)

/**
 * 篩選面板的暫存內容，按下套用才改變清單
 *
 * @property datePeriod 暫存的日期區間
 * @property selectedCategories 暫存的類別，空集合代表全部
 * @property selectedPaymentMethod 暫存的付款方式；`null` 代表全部
 * @property searchText 面板內搜尋類別的文字
 * @property categoryGroups 依搜尋與展開狀態整理好的類別
 * @property hasUnappliedChanges 暫存內容是否和清單目前的條件不同；不同時不能直接滑掉面板
 * @property isDiscardConfirmationShown 是否詢問要不要捨棄修改
 * @property expandedKinds 展開的分組；還沒有任何類別時為 `null`，類別到達後才依預設規則決定
 */
@ConsistentCopyVisibility
public data class OrderListFilterSheet internal constructor(
    val datePeriod: OrderListDatePeriod,
    val selectedCategories: Set<String>,
    val selectedPaymentMethod: String?,
    val searchText: String = "",
    val categoryGroups: List<OrderListCategoryGroup> = emptyList(),
    val hasUnappliedChanges: Boolean = false,
    val isDiscardConfirmationShown: Boolean = false,
    internal val expandedKinds: Set<OrderListCategoryGroupKind>? = null,
) {

    /**
     * 建立只有畫面內容的篩選面板，供平台的預覽與測試使用
     *
     * @param datePeriod 暫存的日期區間
     * @param selectedCategories 暫存的類別
     * @param selectedPaymentMethod 暫存的付款方式
     * @param searchText 搜尋類別的文字
     * @param categoryGroups 整理好的類別
     * @param hasUnappliedChanges 暫存內容是否和清單目前的條件不同
     * @param isDiscardConfirmationShown 是否詢問要不要捨棄修改
     */
    public constructor(
        datePeriod: OrderListDatePeriod,
        selectedCategories: Set<String>,
        selectedPaymentMethod: String?,
        searchText: String,
        categoryGroups: List<OrderListCategoryGroup>,
        hasUnappliedChanges: Boolean,
        isDiscardConfirmationShown: Boolean,
    ) : this(
        datePeriod,
        selectedCategories,
        selectedPaymentMethod,
        searchText,
        categoryGroups,
        hasUnappliedChanges,
        isDiscardConfirmationShown,
        null,
    )

    /** 暫存內容是否有任一項不是全部；面板的清除按鈕只在這時可以按 */
    val hasActiveFilters: Boolean
        get() = datePeriod != OrderListDatePeriod.ALL ||
            selectedCategories.isNotEmpty() ||
            selectedPaymentMethod != null
}

/**
 * 類別選擇器的暫存內容，按下完成才改變清單
 *
 * @property selectedCategories 暫存的類別，空集合代表全部
 * @property searchText 搜尋類別的文字
 * @property categoryGroups 依搜尋與展開狀態整理好的類別
 * @property hasUnappliedChanges 暫存內容是否和清單目前的類別不同；不同時不能直接滑掉選擇器
 * @property isDiscardConfirmationShown 是否詢問要不要捨棄修改
 * @property expandedKinds 展開的分組；還沒有任何類別時為 `null`，類別到達後才依預設規則決定
 */
@ConsistentCopyVisibility
public data class OrderListCategoryPicker internal constructor(
    val selectedCategories: Set<String>,
    val searchText: String = "",
    val categoryGroups: List<OrderListCategoryGroup> = emptyList(),
    val hasUnappliedChanges: Boolean = false,
    val isDiscardConfirmationShown: Boolean = false,
    internal val expandedKinds: Set<OrderListCategoryGroupKind>? = null,
) {

    /**
     * 建立只有畫面內容的類別選擇器，供平台的預覽與測試使用
     *
     * @param selectedCategories 暫存的類別
     * @param searchText 搜尋類別的文字
     * @param categoryGroups 整理好的類別
     * @param hasUnappliedChanges 暫存內容是否和清單目前的條件不同
     * @param isDiscardConfirmationShown 是否詢問要不要捨棄修改
     */
    public constructor(
        selectedCategories: Set<String>,
        searchText: String,
        categoryGroups: List<OrderListCategoryGroup>,
        hasUnappliedChanges: Boolean,
        isDiscardConfirmationShown: Boolean,
    ) : this(
        selectedCategories,
        searchText,
        categoryGroups,
        hasUnappliedChanges,
        isDiscardConfirmationShown,
        null,
    )
}
