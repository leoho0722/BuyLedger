package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.OrderStatus

/** 第一筆訂單的時間：2024-01-01T00:00:00Z */
private const val FIRST_ORDER_EPOCH_MILLIS = 1_704_067_200_000L

/** 相鄰兩筆訂單的間隔；不到一天，所以每一天至少有一筆 */
private const val ORDER_INTERVAL_MILLIS = 40_000_000L

/** 一天的毫秒數；UTC 沒有日光節約時間，每一天等長 */
private const val DAY_MILLIS = 86_400_000L

/** 客戶的人數，依序循環 */
private const val CUSTOMER_COUNT = 120

/** 每筆訂單的商品項數 */
private const val ITEM_COUNT = 3

/** 循環使用的商品類別；不可含有「customer」，否則會改變搜尋的筆數 */
private val categories = listOf("Beauty", "Snacks", "Clothing", "Stationery", "Toys")

/**
 * 建立固定內容的列，每次呼叫都是新的物件
 *
 * @param count 要建立的筆數
 * @return 依時間先後排列的列
 */
internal fun buildSyntheticOrderRows(count: Int): List<SyntheticOrderRow> = List(count, ::buildSyntheticOrderRow)

/**
 * 篩選並依日期分組既有的列，不建立新的列
 *
 * @param rows 依時間先後排列的列
 * @param searchText 搜尋文字，不分大小寫；空字串代表全部
 * @return 有符合的列的日期，依時間先後排列
 */
internal fun groupSyntheticOrderRows(rows: List<SyntheticOrderRow>, searchText: String): List<SyntheticOrderSection> {
    val query = searchText.lowercase()
    val matches = if (query.isEmpty()) rows else rows.filter { query in it.searchText }
    return matches.groupBy { it.dayStartEpochMillis }.map { (day, dayRows) -> SyntheticOrderSection(day, dayRows) }
}

/**
 * 建立一列
 *
 * @param index 從 0 開始的順序，內容全部由它決定
 * @return 金額與搜尋文字都已算好的列
 */
private fun buildSyntheticOrderRow(index: Int): SyntheticOrderRow {
    val createdAt = FIRST_ORDER_EPOCH_MILLIS + index * ORDER_INTERVAL_MILLIS
    val id = "SYN-${index.toString().padStart(length = 6, padChar = '0')}"
    val customerNumber = index % CUSTOMER_COUNT
    val customerName = "customer $customerNumber"
    val itemSummary = (1..ITEM_COUNT).joinToString("\n") { "Item ${index % 97 + it} x$it" }
    val category = categories[index % categories.size]
    return SyntheticOrderRow(
        id = id,
        customerName = customerName,
        customerInitials = "C${customerNumber % 10}",
        itemSummary = itemSummary,
        category = category,
        status = OrderStatus.entries[index % OrderStatus.entries.size].storedValue,
        // 小數的最後一位固定不是 0，寫出來就是正規化的字串
        total = "${1_000 + index % 5_000}.25",
        profit = "${index % 900 - 300}.5",
        dayStartEpochMillis = createdAt - createdAt % DAY_MILLIS,
        searchText = "$id\n$customerName\n$itemSummary\n$category".lowercase(),
    )
}
