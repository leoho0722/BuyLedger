package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import kotlin.test.Test
import kotlin.test.assertEquals

/** 訂單搜尋文字的單元測試 */
class OrderSearchTextTest {

    /** 驗證各欄位依固定順序以半形空格連接並轉成小寫，不含付款方式與開團名稱 */
    @Test
    fun searchableText_各欄位都有值_依序連接並轉小寫() {
        // Given
        val order = makeOrder(
            id = "BL-A1",
            categories = listOf("Snacks", "Tea"),
            paymentMethod = "Card",
            campaignNames = listOf("Spring"),
        ).copy(
            customer = LedgerCustomer(name = "Amy Chen", initials = "AC", tier = CustomerTier.REGULAR),
            orderSource = "Shop",
            items = listOf(
                LedgerOrderItem(id = "1", name = "Tote Bag", quantity = 1, unitPrice = decimal("10")),
                LedgerOrderItem(id = "2", name = "帽子", quantity = 1, unitPrice = decimal("5")),
            ),
        )

        // When
        val text = order.searchableText

        // Then
        assertEquals("bl-a1 amy chen ac shop twd snacks tea tote bag 帽子", text)
    }

    /** 驗證空字串的欄位仍占一格 */
    @Test
    fun searchableText_欄位是空字串_仍占一格() {
        // Given
        val order = makeOrder(id = "A1", customerName = "")

        // When
        val text = order.searchableText

        // Then
        assertEquals("a1    twd", text)
    }

    /** 驗證全形與變音符號只轉小寫，不轉成半形或去掉符號 */
    @Test
    fun lowercasedForSearch_全形與變音符號_只轉小寫() {
        // Given
        val text = "ＡＢＣ É"

        // When
        val lowercased = text.lowercasedForSearch()

        // Then
        assertEquals("ａｂｃ é", lowercased)
    }

    /** 驗證字尾與字中的 Σ 都轉成 σ，原本就是 ς 的字不變 */
    @Test
    fun lowercasedForSearch_希臘字母Σ_不依前後文() {
        // Given
        val text = "ΟΔΟΣ ΣΑ ς Σ"

        // When
        val lowercased = text.lowercasedForSearch()

        // Then
        assertEquals("οδοσ σα ς σ", lowercased)
    }

    /** 驗證查詢文字不分大小寫、忽略頭尾空白，空白的查詢符合每一筆 */
    @Test
    fun matches_大小寫與頭尾空白不同_仍然符合() {
        // Given
        val key = makeOrder(id = "A1", customerName = "Amy Chen").searchKey
        val queries = listOf("amy", " AMY C ", "", "  ", "bob")

        // When
        val results = queries.map { OrderSearchQuery(it).matches(key) }

        // Then
        assertEquals(listOf(true, true, true, true, false), results)
    }

    /** 驗證「が」的兩種寫法互相找得到，而「か」與沒有重音的字母找不到加了符號的字 */
    @Test
    fun matches_同一個字的兩種寫法_互相符合而且不忽略符號() {
        // Given
        val composed = makeOrder(id = "A1", customerName = "\u304C\u00E9").searchKey
        val decomposed = makeOrder(id = "A1", customerName = "\u304B\u3099e\u0301").searchKey
        val queries = listOf("\u304C", "\u304B\u3099", "\u00E9", "\u304B", "e")

        // When
        val results = listOf(composed, decomposed).map { key -> queries.map { OrderSearchQuery(it).matches(key) } }

        // Then
        assertEquals(List(2) { listOf(true, true, true, false, false) }, results)
    }

    /** 驗證全形與半形字母視為不同 */
    @Test
    fun matches_全形與半形_不符合() {
        // Given
        val key = makeOrder(id = "1", customerName = "ＡＢＣ").searchKey

        // When
        val matches = OrderSearchQuery("ABC").matches(key)

        // Then
        assertEquals(false, matches)
    }
}
