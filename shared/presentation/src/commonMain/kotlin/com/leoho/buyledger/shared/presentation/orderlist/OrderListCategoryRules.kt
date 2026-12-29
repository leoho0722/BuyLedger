package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupNameOrdering
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.containsLoosely
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.domain.evaluatingAutoClose

/**
 * 一組類別的完整清單
 *
 * @property kind 分組的種類
 * @property categories 這一組的類別，依名稱排序
 */
internal data class OrderListCategoryList(val kind: OrderListCategoryGroupKind, val categories: List<String>)

/**
 * 可以篩選的類別：主檔的類別加上訂單用到的類別
 *
 * 訂單的類別去掉頭尾空白、略過空的項目；不同寫法的同一個名稱只留一個，以主檔的寫法優先
 *
 * @param orders 全部訂單
 * @param catalog 主檔的類別
 * @param nameCollator 名稱的排序規則
 * @return 依名稱排序的類別
 */
internal fun mergedCategories(
    orders: List<LedgerOrder>,
    catalog: List<String>,
    nameCollator: NameCollator,
): List<String> {
    val fromOrders = orders
        .asSequence()
        .flatMap { it.categories }
        .map { it.trimmedWhitespace() }
        .filter { it.isNotEmpty() }
    return (catalog.asSequence() + fromOrders)
        .distinctBy { nameKey(it) }
        .sortedWith(LookupNameOrdering(nameCollator))
        .toList()
}

/**
 * 可以篩選的付款方式：主檔的付款方式加上訂單用到、主檔沒有的名稱
 *
 * @param orders 全部訂單
 * @param catalog 主檔的付款方式名稱
 * @param nameCollator 名稱的排序規則
 * @return 依名稱排序的付款方式
 */
internal fun availablePaymentMethods(
    orders: List<LedgerOrder>,
    catalog: List<String>,
    nameCollator: NameCollator,
): List<String> {
    val fromOrders = orders
        .asSequence()
        .map { it.paymentMethod.trimmedWhitespace() }
        .filter { it.isNotEmpty() }
    return (catalog.asSequence() + fromOrders)
        .distinctBy { nameKey(it) }
        .sortedWith(LookupNameOrdering(nameCollator))
        .toList()
}

/**
 * 把類別分成「進行中開團用到的」與「其他」
 *
 * 開團先依結單日推得實際狀態，再看進行中開團的訂單用到哪些類別；沒有類別的分組不列出
 *
 * @param categories 依名稱排序的全部類別
 * @param orders 全部訂單
 * @param campaigns 全部開團
 * @param moment 判斷開團是否過了結單日的時間與曆法
 * @return 進行中的分組排在前面
 */
internal fun orderCategoryLists(
    categories: List<String>,
    orders: List<LedgerOrder>,
    campaigns: List<Campaign>,
    moment: OrderListMoment,
): List<OrderListCategoryList> {
    if (categories.isEmpty()) return emptyList()
    val ongoingCampaignKeys = campaigns
        .map { it.evaluatingAutoClose(moment.now, moment.calendar) }
        .filter { it.status == CampaignStatus.ONGOING }
        .mapTo(mutableSetOf()) { nameKey(it.name) }
    val ongoingCategoryKeys = orders
        .asSequence()
        .filter { order -> order.campaignNames.any { nameKey(it) in ongoingCampaignKeys } }
        .flatMap { it.categories }
        .map { it.trimmedWhitespace() }
        .filter { it.isNotEmpty() }
        .mapTo(mutableSetOf()) { nameKey(it) }
    val (ongoing, closed) = categories.partition { nameKey(it) in ongoingCategoryKeys }
    return listOf(
        OrderListCategoryList(OrderListCategoryGroupKind.ONGOING, ongoing),
        OrderListCategoryList(OrderListCategoryGroupKind.CLOSED, closed),
    ).filter { it.categories.isNotEmpty() }
}

/**
 * 面板或選擇器第一次有類別時展開哪些分組，之後由使用者自己展開或收合
 *
 * 進行中的分組展開；其他分組在含有已勾選的類別，或沒有進行中分組時展開
 *
 * @param lists 目前的分組
 * @param selected 已勾選的類別
 * @return 要展開的分組種類
 */
internal fun initialExpandedKinds(
    lists: List<OrderListCategoryList>,
    selected: Set<String>,
): Set<OrderListCategoryGroupKind> {
    val selectedKeys = selected.mapTo(mutableSetOf()) { nameKey(it) }
    val hasOngoing = lists.any { it.kind == OrderListCategoryGroupKind.ONGOING }
    return lists
        .filter { list ->
            list.kind == OrderListCategoryGroupKind.ONGOING ||
                !hasOngoing ||
                list.categories.any { nameKey(it) in selectedKeys }
        }.mapTo(mutableSetOf()) { it.kind }
}

/**
 * 依搜尋文字與展開狀態整理要顯示的分組
 *
 * 搜尋忽略大小寫與變音符號，搜尋中所有分組都展開，沒有符合類別的分組不列出
 *
 * @param lists 目前的分組
 * @param expandedKinds 使用者展開的分組
 * @param selected 暫存中勾選的類別
 * @param searchText 搜尋文字，頭尾的空白不算
 * @return 要顯示的分組
 */
internal fun displayCategoryGroups(
    lists: List<OrderListCategoryList>,
    expandedKinds: Set<OrderListCategoryGroupKind>,
    selected: Set<String>,
    searchText: String,
): List<OrderListCategoryGroup> {
    val query = searchText.trimmedWhitespace()
    val selectedKeys = selected.mapTo(mutableSetOf()) { nameKey(it) }
    return lists.mapNotNull { list ->
        val matching = if (query.isEmpty()) list.categories else list.categories.filter { it.containsLoosely(query) }
        if (matching.isEmpty()) return@mapNotNull null
        val isExpanded = query.isNotEmpty() || list.kind in expandedKinds
        OrderListCategoryGroup(
            kind = list.kind,
            visibleCategories = if (isExpanded) matching else emptyList(),
            displayedCount = matching.size,
            selectedCount = list.categories.count { nameKey(it) in selectedKeys },
            isExpanded = isExpanded,
        )
    }
}

/**
 * 勾選或取消勾選一個類別
 *
 * @param category 類別名稱
 * @return 原本有同一個名稱時拿掉它，否則加上 [category]
 */
internal fun Set<String>.togglingCategory(category: String): Set<String> {
    val key = nameKey(category)
    val remaining = filterTo(mutableSetOf()) { nameKey(it) != key }
    return if (remaining.size < size) remaining else remaining + category
}
