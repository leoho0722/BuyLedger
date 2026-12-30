package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.coremodel.trimmedWhitespace

/**
 * 開啟篩選面板，暫存內容是清單目前的條件；類別選擇器同時關閉
 *
 * @return 開啟面板的狀態
 */
internal fun OrderListState.openingFilterSheet(): OrderListState = copy(
    filterSheet = OrderListFilterSheet(
        datePeriod = datePeriod,
        selectedCategories = selectedCategories,
        selectedPaymentMethod = selectedPaymentMethod,
    ),
    categoryPicker = null,
).withSynchronizedSheets()

/**
 * 開啟類別選擇器，暫存內容是清單目前的類別；篩選面板同時關閉
 *
 * @return 開啟選擇器的狀態
 */
internal fun OrderListState.openingCategoryPicker(): OrderListState = copy(
    categoryPicker = OrderListCategoryPicker(selectedCategories = selectedCategories),
    filterSheet = null,
).withSynchronizedSheets()

/**
 * 修改開啟中的篩選面板
 *
 * @param change 由目前的面板算出新的面板
 * @return 面板沒有開啟時不變
 */
internal fun OrderListState.updatingSheet(change: OrderListFilterSheet.() -> OrderListFilterSheet): OrderListState {
    val sheet = filterSheet ?: return this
    return copy(filterSheet = sheet.change()).withSynchronizedSheets()
}

/**
 * 修改開啟中的類別選擇器
 *
 * @param change 由目前的選擇器算出新的選擇器
 * @return 選擇器沒有開啟時不變
 */
internal fun OrderListState.updatingPicker(
    change: OrderListCategoryPicker.() -> OrderListCategoryPicker,
): OrderListState {
    val picker = categoryPicker ?: return this
    return copy(categoryPicker = picker.change()).withSynchronizedSheets()
}

/**
 * 展開或收合一組類別；搜尋中一律展開，不記錄
 *
 * @param kind 分組的種類
 * @return 更新展開狀態的面板
 */
internal fun OrderListFilterSheet.togglingGroup(kind: OrderListCategoryGroupKind): OrderListFilterSheet =
    if (searchText.isSearchingCategories()) this else copy(expandedKinds = expandedKinds.orEmpty().toggling(kind))

/**
 * 展開或收合一組類別；搜尋中一律展開，不記錄
 *
 * @param kind 分組的種類
 * @return 更新展開狀態的選擇器
 */
internal fun OrderListCategoryPicker.togglingGroup(kind: OrderListCategoryGroupKind): OrderListCategoryPicker =
    if (searchText.isSearchingCategories()) this else copy(expandedKinds = expandedKinds.orEmpty().toggling(kind))

/**
 * 依最新的類別、清單條件與暫存內容，重新整理面板與選擇器
 *
 * @return 兩者的分組與「有沒有修改」都是最新的狀態
 */
internal fun OrderListState.withSynchronizedSheets(): OrderListState {
    val lists = inputs.data?.categoryLists.orEmpty()
    return copy(
        filterSheet = filterSheet?.let { sheet ->
            val kinds = sheet.expandedKinds ?: defaultExpandedKinds(lists, sheet.selectedCategories)
            sheet.copy(
                expandedKinds = kinds,
                categoryGroups =
                displayCategoryGroups(lists, kinds.orEmpty(), sheet.selectedCategories, sheet.searchText),
                hasUnappliedChanges = sheet.datePeriod != datePeriod ||
                    sheet.selectedCategories != selectedCategories ||
                    sheet.selectedPaymentMethod != selectedPaymentMethod,
            )
        },
        categoryPicker = categoryPicker?.let { picker ->
            val kinds = picker.expandedKinds ?: defaultExpandedKinds(lists, picker.selectedCategories)
            picker.copy(
                expandedKinds = kinds,
                categoryGroups =
                displayCategoryGroups(lists, kinds.orEmpty(), picker.selectedCategories, picker.searchText),
                hasUnappliedChanges = picker.selectedCategories != selectedCategories,
            )
        },
    )
}

/**
 * 第一次有類別時預設展開的分組
 *
 * @param lists 目前的分組
 * @param selected 暫存中勾選的類別
 * @return 還沒有任何類別時為 `null`
 */
private fun defaultExpandedKinds(
    lists: List<OrderListCategoryList>,
    selected: Set<String>,
): Set<OrderListCategoryGroupKind>? = if (lists.isEmpty()) null else initialExpandedKinds(lists, selected)

/**
 * 搜尋框的內容是否算是在搜尋類別
 *
 * @return 去掉頭尾空白後還有內容時為 `true`
 */
private fun String.isSearchingCategories(): Boolean = trimmedWhitespace().isNotEmpty()

/**
 * 加入或移除一個分組種類
 *
 * @param kind 分組的種類
 * @return 原本有時移除，沒有時加入
 */
private fun Set<OrderListCategoryGroupKind>.toggling(
    kind: OrderListCategoryGroupKind,
): Set<OrderListCategoryGroupKind> = if (kind in this) this - kind else this + kind
