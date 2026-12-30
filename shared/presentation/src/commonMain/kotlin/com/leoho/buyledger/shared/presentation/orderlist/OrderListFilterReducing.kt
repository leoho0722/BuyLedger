package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.Next

/**
 * 套用一次條件的修改
 *
 * @param change 由目前的狀態算出新的條件
 * @return 條件有變時重新挑選列並通知父層，列還沒跟上帳本時延後通知
 */
internal fun OrderListState.filtering(change: OrderListState.() -> OrderListState): OrderListNext {
    val changed = change()
    val isSame = changed.searchText == searchText &&
        changed.statusFilter == statusFilter &&
        changed.datePeriod == datePeriod &&
        changed.selectedCategories == selectedCategories &&
        changed.selectedPaymentMethod == selectedPaymentMethod
    if (isSame) return Next(changed.withSynchronizedSheets())
    return changed.refiltered().withSynchronizedSheets().notifyingFiltersChanged()
}

/**
 * 條件改變後通知父層
 *
 * 父層依列判斷正在看的訂單有沒有列出，列還沒依最近讀到的訂單整理時，等整理好才通知；整理失敗或讀取失敗時依目前的列判斷
 *
 * @param effects 要一併啟動的副作用
 * @return 可以判斷時附上通知，否則記下等待
 */
private fun OrderListState.notifyingFiltersChanged(
    effects: List<Effect<OrderListIntent>> = emptyList(),
): OrderListNext {
    val ledger = inputs.ledger
    val isRowsStale = ledger != null && inputs.data?.orders !== ledger.orders && !inputs.isDerivationFailed
    return Next(
        copy(inputs = inputs.copy(isFilterResultPending = isRowsStale)),
        effects,
        outputs = if (isRowsStale) emptyList() else listOf(OrderListOutput.FiltersChanged),
    )
}

/**
 * 清除日期、類別與付款方式；搜尋文字與狀態保留
 *
 * @return 三個條件都沒有選時不變
 */
internal fun OrderListState.clearingFilters(): OrderListNext = filtering {
    copy(datePeriod = OrderListDatePeriod.ALL, selectedCategories = emptySet(), selectedPaymentMethod = null)
}

/**
 * 其他功能要求只看一部分訂單：狀態與日期改回全部，付款方式保留
 *
 * 條件沒有改變時也通知父層，正在看的訂單可能本來就沒有列出
 *
 * @param searchText 新的搜尋文字
 * @param categories 新的類別
 * @param readDateContext 讀取現在時間與曆法的副作用
 * @return 套用後的清單，並更新日期脈絡
 */
internal fun OrderListState.showingOnly(
    searchText: String,
    categories: Set<String>,
    readDateContext: Effect<OrderListIntent>,
): OrderListNext {
    val changed = copy(
        searchText = searchText,
        statusFilter = null,
        datePeriod = OrderListDatePeriod.ALL,
        selectedCategories = categories,
    )
    return changed.refiltered().withSynchronizedSheets().notifyingFiltersChanged(listOf(readDateContext))
}

/**
 * 清除篩選面板的暫存內容
 *
 * @return 面板沒有開啟時不變
 */
internal fun OrderListState.clearingSheet(): OrderListState = updatingSheet {
    copy(datePeriod = OrderListDatePeriod.ALL, selectedCategories = emptySet(), selectedPaymentMethod = null)
}

/**
 * 套用篩選面板的暫存內容並關閉面板
 *
 * @return 面板沒有開啟時不變
 */
internal fun OrderListState.applyingSheet(): OrderListNext {
    val sheet = filterSheet ?: return Next(this)
    return filtering {
        copy(
            datePeriod = sheet.datePeriod,
            selectedCategories = sheet.selectedCategories,
            selectedPaymentMethod = sheet.selectedPaymentMethod,
            filterSheet = null,
        )
    }
}

/**
 * 篩選面板按下取消
 *
 * @return 有修改時詢問，沒有修改時關閉
 */
internal fun OrderListState.cancellingSheet(): OrderListState {
    val sheet = filterSheet ?: return this
    if (!sheet.hasUnappliedChanges) return copy(filterSheet = null)
    return updatingSheet { copy(isDiscardConfirmationShown = true) }
}

/**
 * 套用類別選擇器的暫存內容並關閉
 *
 * @return 選擇器沒有開啟時不變
 */
internal fun OrderListState.applyingPicker(): OrderListNext {
    val picker = categoryPicker ?: return Next(this)
    return filtering { copy(selectedCategories = picker.selectedCategories, categoryPicker = null) }
}

/**
 * 類別選擇器按下取消
 *
 * @return 有修改時詢問，沒有修改時關閉
 */
internal fun OrderListState.cancellingPicker(): OrderListState {
    val picker = categoryPicker ?: return this
    if (!picker.hasUnappliedChanges) return copy(categoryPicker = null)
    return updatingPicker { copy(isDiscardConfirmationShown = true) }
}
