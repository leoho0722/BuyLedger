package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.domain.LedgerReadOrder
import com.leoho.buyledger.shared.domain.canMerge
import com.leoho.buyledger.shared.domain.itemSummary
import com.leoho.buyledger.shared.domain.searchKey
import com.leoho.buyledger.shared.domain.summary
import com.leoho.buyledger.shared.presentation.statistics.toCanonicalText
import kotlinx.datetime.LocalDate

/**
 * 依帳本、主檔與日期脈絡整理好的列與選項
 *
 * 內容完全由 [orders]、[campaigns]、[catalog] 與 [moment] 決定，所以比較時只看這幾項；文字只寫筆數，不帶客戶資料
 *
 * @property orders 整理用的訂單
 * @property campaigns 整理用的開團
 * @property catalog 整理用的主檔
 * @property moment 整理用的時間與曆法
 * @property rowsGeneration 列物件的版本，重建列物件時加一
 * @property rows 全部訂單的列，順序和 [orders] 相同
 * @property days 每一列在 [moment] 的時區屬於哪一天
 * @property sectionSequence 分組時走訪 [rows] 的索引順序：日期由新到舊，時間相同時依編號
 * @property categoryLists 依開團狀態分好的類別
 * @property options 篩選可以選的內容
 */
internal class OrderListData(
    val orders: List<LedgerOrder>,
    val campaigns: List<Campaign>,
    val catalog: OrderListCatalog,
    val moment: OrderListMoment,
    val rowsGeneration: Long,
    val rows: List<OrderListRow>,
    val days: List<LocalDate>,
    val sectionSequence: List<Int>,
    val categoryLists: List<OrderListCategoryList>,
    val options: OrderListFilterOptions,
) {

    /**
     * 整理用的訂單與開團是同一個實例，而且主檔、時間與版本相同時相等
     *
     * @param other 比較的對象
     * @return 相等時為 `true`
     */
    override fun equals(other: Any?): Boolean = other is OrderListData &&
        orders === other.orders &&
        campaigns === other.campaigns &&
        catalog == other.catalog &&
        moment == other.moment &&
        rowsGeneration == other.rowsGeneration

    /**
     * 由版本與筆數算出，不走訪清單
     *
     * @return 雜湊值
     */
    override fun hashCode(): Int = 31 * rowsGeneration.hashCode() + rows.size

    /**
     * 只寫出版本與筆數
     *
     * @return 不含訂單內容的文字
     */
    override fun toString(): String = "OrderListData(rows=${rows.size}, rowsGeneration=$rowsGeneration)"
}

/**
 * 整理列物件與篩選選項
 *
 * 訂單清單和 [previous] 是同一個實例時沿用它的列物件
 *
 * @param orders 全部訂單
 * @param campaigns 全部開團
 * @param catalog 類別與付款方式主檔
 * @param moment 目前的時間與曆法
 * @param previous 上一次整理的結果；第一次是 `null`
 * @param nameCollator 名稱的排序規則
 * @return 整理好的內容
 */
internal fun makeOrderListData(
    orders: List<LedgerOrder>,
    campaigns: List<Campaign>,
    catalog: OrderListCatalog,
    moment: OrderListMoment,
    previous: OrderListData?,
    nameCollator: NameCollator,
): OrderListData {
    val reused = previous?.takeIf { it.orders === orders }
    val calendar = moment.calendar
    val categories = mergedCategories(orders, catalog.categories, nameCollator)
    val paymentMethods = availablePaymentMethods(orders, catalog.paymentMethodNames, nameCollator)
    return OrderListData(
        orders = orders,
        campaigns = campaigns,
        catalog = catalog,
        moment = moment,
        rowsGeneration = reused?.rowsGeneration ?: ((previous?.rowsGeneration ?: 0L) + 1),
        rows = reused?.rows ?: orders.map { it.toOrderListRow() },
        days = if (reused != null && reused.moment.calendar == calendar) {
            reused.days
        } else {
            orders.map { calendar.localDate(it.date) }
        },
        sectionSequence = reused?.sectionSequence
            ?: orders.indices.sortedWith { lhs, rhs -> LedgerReadOrder.compare(orders[lhs], orders[rhs]) },
        categoryLists = orderCategoryLists(categories, orders, campaigns, moment),
        options = OrderListFilterOptions(
            availableCategories = categories,
            hasAvailableCategories = catalog.categories.isNotEmpty() ||
                orders.any { order -> order.categories.any { it.trimmedWhitespace().isNotEmpty() } },
            availablePaymentMethods = paymentMethods,
            hasOrders = orders.isNotEmpty(),
        ),
    )
}

/**
 * 算出一筆訂單的列
 *
 * @return 列的顯示內容與篩選用的比較字串
 */
internal fun LedgerOrder.toOrderListRow(): OrderListRow {
    val summary = summary
    return OrderListRow(
        id = id,
        customerName = customer.name,
        status = status,
        orderedAtEpochMillis = date.toEpochMilliseconds(),
        itemSummary = itemSummary,
        categories = categories.map { it.trimmedWhitespace() }.filter { it.isNotEmpty() },
        revenue = summary.revenue.toCanonicalText(),
        profit = summary.profit.toCanonicalText(),
        canMerge = status.canMerge(),
        date = date,
        searchKey = searchKey,
        categoryKeys = categories.mapTo(mutableSetOf()) { nameKey(it) },
        paymentKey = nameKey(paymentMethod),
    )
}
