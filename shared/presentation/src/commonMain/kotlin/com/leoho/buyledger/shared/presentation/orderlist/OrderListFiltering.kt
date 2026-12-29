package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.domain.OrderSearchQuery
import kotlinx.datetime.DateTimeUnit
import kotlinx.datetime.LocalDate
import kotlinx.datetime.minus

/**
 * 以目前的條件重新挑選列與分組，列物件沿用整理好的那一份
 *
 * @return 更新了列、分組與全選判斷的狀態；還沒有整理好的內容時不變
 */
internal fun OrderListState.refiltered(): OrderListState {
    val data = inputs.data ?: return this
    val isListed = listedRows(data, data.moment)
    val listed = data.rows.filterIndexed { index, _ -> isListed[index] }
    return copy(
        rows = listed,
        sections = data.sections(isListed),
        isAllSelected = listed.areAllSelected(selectedOrderIds),
    )
}

/**
 * 換掉勾選的訂單
 *
 * @param ids 勾選的訂單編號
 * @return 更新了勾選與全選判斷的狀態
 */
internal fun OrderListState.selecting(ids: Set<String>): OrderListState =
    copy(selectedOrderIds = ids, isAllSelected = rows.areAllSelected(ids))

/**
 * 判斷每一列是否符合目前的搜尋與篩選
 *
 * @param data 整理好的內容
 * @param moment 判斷日期區間採用的時間與曆法
 * @return 和 [OrderListData.rows] 對齊的判斷結果
 */
internal fun OrderListState.listedRows(data: OrderListData, moment: OrderListMoment): BooleanArray {
    val query = OrderSearchQuery(searchText)
    val dateRange = datePeriod.range(moment.now, moment.calendar)
    val categoryKeys = selectedCategories.mapTo(mutableSetOf()) { nameKey(it) }
    val paymentKey = selectedPaymentMethod?.let { nameKey(it) }
    return BooleanArray(data.rows.size) { index ->
        val row = data.rows[index]
        (statusFilter == null || row.status == statusFilter) &&
            (dateRange == null || row.date in dateRange) &&
            (categoryKeys.isEmpty() || row.categoryKeys.any { it in categoryKeys }) &&
            (paymentKey == null || row.paymentKey == paymentKey) &&
            query.matches(row.searchKey)
    }
}

/**
 * 日期脈絡改變後，多排除了哪些原本符合的訂單
 *
 * 以新的內容分別套用舊的與新的時間，帳本內容同時改變造成的差異不算在內
 *
 * @param previous 上一次整理的結果；第一次是 `null`
 * @param data 這次整理的結果
 * @return 用舊的時間符合、用新的時間不符合的訂單編號
 */
internal fun OrderListState.newlyExcludedIds(previous: OrderListData?, data: OrderListData): List<String> {
    if (previous == null || previous.moment == data.moment) return emptyList()
    val wasListed = listedRows(data, previous.moment)
    val isListed = listedRows(data, data.moment)
    return data.rows.indices
        .filter { wasListed[it] && !isListed[it] }
        .map { data.rows[it].id }
}

/**
 * 把符合條件的列依日期分組
 *
 * @param isListed 和 [OrderListData.rows] 對齊的判斷結果
 * @return 由新到舊的日期區段
 */
private fun OrderListData.sections(isListed: BooleanArray): List<OrderListSection> {
    val calendar = moment.calendar
    val today = calendar.localDate(moment.now)
    val rowsByDay = LinkedHashMap<LocalDate, MutableList<OrderListRow>>()
    for (index in sectionSequence) {
        if (isListed[index]) rowsByDay.getOrPut(days[index]) { mutableListOf() }.add(rows[index])
    }
    return rowsByDay.map { (day, dayRows) ->
        OrderListSection(
            kind = sectionKind(day, today),
            dayStartEpochMillis = calendar.startOfDay(day).toEpochMilliseconds(),
            rows = dayRows,
        )
    }
}

/**
 * 判斷日期和今天的關係
 *
 * @param day 區段的日期
 * @param today 今天
 * @return 區段的種類
 */
private fun sectionKind(day: LocalDate, today: LocalDate): OrderListSectionKind = when {
    day == today -> OrderListSectionKind.TODAY
    day == today.minus(1, DateTimeUnit.DAY) -> OrderListSectionKind.YESTERDAY
    day.year == today.year -> OrderListSectionKind.SAME_YEAR
    else -> OrderListSectionKind.OTHER_YEAR
}

/**
 * 列出的訂單是否全部勾選
 *
 * @param ids 勾選的訂單編號
 * @return 至少列出一筆而且每一筆都勾選時為 `true`
 */
private fun List<OrderListRow>.areAllSelected(ids: Set<String>): Boolean = isNotEmpty() && all { it.id in ids }
