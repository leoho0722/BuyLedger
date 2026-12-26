package com.leoho.buyledger.shared.presentation.ordermerge

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.containsLoosely
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.domain.LedgerReadOrder
import com.leoho.buyledger.shared.domain.canMergeInto
import com.leoho.buyledger.shared.domain.itemSummary
import com.leoho.buyledger.shared.presentation.statistics.LedgerMoment
import com.leoho.buyledger.shared.presentation.statistics.toCanonicalText
import kotlinx.datetime.DateTimeUnit
import kotlinx.datetime.LocalDate
import kotlinx.datetime.minus

/**
 * 全部候選列與建立它們時的資料；搜尋只篩選與分組這些列
 *
 * @property currencyCode 主訂單的幣別代碼
 * @property customerName 主訂單的客戶名稱
 * @property rows 依訂單清單順序排列的候選列
 * @property calendarSettings 這次建立採用的曆法設定
 */
internal data class OrderMergeBoard(
    val currencyCode: String,
    val customerName: String,
    val rows: List<OrderMergeRow>,
    val calendarSettings: LedgerCalendarSettings,
)

/**
 * 一筆候選訂單的列與分組、搜尋用的資料
 *
 * @property candidate 畫面顯示的列
 * @property searchText 搜尋比對的文字
 * @property dayKind 訂單日期和建立當下的關係
 * @property dayStartEpochMillis 訂單日期那一天開始的時間
 */
internal data class OrderMergeRow(
    val candidate: OrderMergeCandidate,
    val searchText: String,
    val dayKind: OrderMergeDayKind,
    val dayStartEpochMillis: Long,
)

/**
 * 建立候選列
 *
 * @param primary 主訂單
 * @param orders 全部訂單
 * @param moment 判斷今天與昨天的時間與曆法
 * @return 候選列
 */
internal fun buildOrderMergeBoard(
    primary: LedgerOrder,
    orders: List<LedgerOrder>,
    moment: LedgerMoment,
): OrderMergeBoard {
    val today = moment.calendar.localDate(moment.now)
    val rows = orders
        .filter { it.canMergeInto(primary) }
        .sortedWith(LedgerReadOrder)
        .map { it.toMergeRow(moment.calendar, today) }
    return OrderMergeBoard(primary.currency.storedValue, primary.customer.name, rows, moment.calendarSettings)
}

/**
 * 依搜尋文字篩選候選列，再依日期分組
 *
 * @param searchText 搜尋框的文字；去除前後空白後是空的時不篩選
 * @return 依日期由新到舊排列的區段
 */
internal fun OrderMergeBoard.sections(searchText: String): List<OrderMergeSection> {
    val query = searchText.trimmedWhitespace()
    val matched = if (query.isEmpty()) rows else rows.filter { it.searchText.containsLoosely(query) }
    // 列依訂單日期排列，分組保留第一次出現的順序，區段就是由新到舊
    val days = matched.groupBy { it.dayStartEpochMillis }.values.toList()
    val notice = OrderMergeFilterNotice(currencyCode, customerName)
    return days.mapIndexed { index, day ->
        OrderMergeSection(
            dayKind = day.first().dayKind,
            dayStartEpochMillis = day.first().dayStartEpochMillis,
            candidates = day.map { it.candidate },
            filterNotice = notice.takeIf { index == days.lastIndex },
        )
    }
}

/**
 * 轉成候選列
 *
 * @param calendar 判斷日期的曆法
 * @param today 建立當下的日期
 * @return 候選列
 */
private fun LedgerOrder.toMergeRow(calendar: LedgerCalendar, today: LocalDate): OrderMergeRow {
    val day = calendar.localDate(date)
    return OrderMergeRow(
        candidate = OrderMergeCandidate(
            id = id,
            customerName = customer.name,
            itemSummary = itemSummary,
            categories = categories.map { it.trimmedWhitespace() }.filter { it.isNotEmpty() },
            chargedAmount = chargedAmount.toCanonicalText(),
            dateEpochMillis = date.toEpochMilliseconds(),
        ),
        searchText = (listOf(id, customer.name) + categories + items.map { it.name }).joinToString(" "),
        dayKind = dayKind(day, today),
        dayStartEpochMillis = calendar.startOfDay(day).toEpochMilliseconds(),
    )
}

/**
 * 判斷日期和今天的關係
 *
 * @param date 訂單的日期
 * @param today 今天
 * @return 日期的種類
 */
private fun dayKind(date: LocalDate, today: LocalDate): OrderMergeDayKind = when {
    date == today -> OrderMergeDayKind.TODAY
    date == today.minus(1, DateTimeUnit.DAY) -> OrderMergeDayKind.YESTERDAY
    date.year == today.year -> OrderMergeDayKind.SAME_YEAR
    else -> OrderMergeDayKind.OTHER_YEAR
}
