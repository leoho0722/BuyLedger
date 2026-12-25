package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.composedText

/**
 * 訂單清單搜尋用的文字
 *
 * 依序是訂單編號、客戶名稱、客戶縮寫、訂單來源、幣別代碼、各個類別與各項商品名稱，以半形空格連接後轉成小寫；
 * 空字串的欄位一樣占一格。除了小寫以外不做其他正規化，比對用 [searchKey]
 */
public val LedgerOrder.searchableText: String
    get() {
        val fields = listOf(id, customer.name, customer.initials, orderSource, currency.storedValue)
        return (fields + categories + items.map { it.name }).joinToString(" ").lowercasedForSearch()
    }

/** 和 [OrderSearchQuery] 比對用的文字；一筆訂單只需要算一次 */
public val LedgerOrder.searchKey: String
    get() = composedText(searchableText)

/**
 * 訂單清單的一次搜尋；同一個字的不同寫法視為相同，全形與半形、有沒有變音符號視為不同
 *
 * @param text 使用者輸入的文字，頭尾的空白不算
 */
public class OrderSearchQuery(text: String) {

    /** 和 [LedgerOrder.searchKey] 以相同規則轉換過的查詢文字 */
    private val key = composedText(text.trim().lowercasedForSearch())

    /**
     * 訂單是否符合這次搜尋
     *
     * @param searchKey 訂單的 [LedgerOrder.searchKey]
     * @return 包含查詢文字時為 `true`；查詢文字是空的時每一筆都符合
     */
    public fun matches(searchKey: String): Boolean = searchKey.contains(key)
}

/**
 * 轉成 [searchableText] 使用的小寫
 *
 * 和 Swift 的 `lowercased()` 相同，每個字各自轉換：Kotlin 的 `lowercase()` 會依前後文把字尾的 Σ 轉成 ς，
 * 這裡一律轉成 σ
 *
 * @return 小寫字串
 */
internal fun String.lowercasedForSearch(): String = split('\u03A3').joinToString("\u03C3") { it.lowercase() }
