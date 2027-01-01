package com.leoho.buyledger.ui.navigation

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試一個分頁的返回堆疊怎麼加入、移除與保存每一層 */
class TabBackStackTest {

    /** 受測的返回堆疊 */
    private val backStack = makeBackStack()

    /** 由下而上的畫面 */
    private val keys: List<AppScreenKey>
        get() = backStack.entries.map { it.key }

    // spectra-scenario: android-app / Two entries of the same screen type
    /** 驗證移除後再開啟相同的畫面時編號不同，不會拿到上一個畫面的 Store */
    @Test
    fun push_移除後開啟相同的畫面_編號不重複() {
        // Given
        backStack.push(DETAIL_A)
        val firstId = backStack.entries.last().id
        backStack.pop()

        // When
        listOf(DETAIL_A, EDIT_A, DETAIL_A).forEach(backStack::push)

        // Then
        assertEquals(listOf(AppScreenKey.OrderList, DETAIL_A, EDIT_A, DETAIL_A), keys)
        val ids = backStack.entries.map { it.id }
        assertEquals(ids.toSet().size, ids.size)
        assertFalse(firstId in ids)
    }

    /** 驗證最上層已經是相同的畫面時不再加一層，連點兩下只開啟一次 */
    @Test
    fun push_最上層已經是相同的畫面_不做事() {
        // Given
        backStack.push(DETAIL_A)
        val entries = backStack.entries

        // When
        backStack.push(DETAIL_A)

        // Then
        assertEquals(entries, backStack.entries)
    }

    /** 驗證第一個畫面不會被任何操作移除或換掉 */
    @Test
    fun remove_只剩第一個畫面_不移除() {
        // Given
        val entries = backStack.entries

        // When
        backStack.pop()
        backStack.popToRoot()
        backStack.replaceTop(DETAIL_A)
        backStack.remove(entries.single().id)
        backStack.removeAll { true }

        // Then
        assertEquals(entries, backStack.entries)
    }

    /** 驗證開啟另一個詳情時換掉原本的，同一個詳情則沿用同一層並收掉上面的畫面 */
    @Test
    fun showAboveRoot_相同與不同的畫面_沿用或取代() {
        // Given
        backStack.push(DETAIL_A)
        backStack.push(EDIT_A)
        val firstEntry = backStack.entries[1]

        // When
        backStack.showAboveRoot(DETAIL_A)
        val afterSameKey = backStack.entries.drop(1)
        backStack.showAboveRoot(DETAIL_B)

        // Then
        assertEquals(listOf(firstEntry), afterSameKey)
        assertEquals(listOf(AppScreenKey.OrderList, DETAIL_B), keys)
        assertFalse(backStack.entries.last().id == firstEntry.id)
    }

    /** 驗證移除中間的一層時，上面的表單保留原本的那一層；編號已經不在時不做事 */
    @Test
    fun remove_中間的一層_上面的畫面保留() {
        // Given
        backStack.push(DETAIL_A)
        backStack.push(EDIT_A)
        val (root, detail, form) = backStack.entries

        // When
        repeat(2) { backStack.remove(detail.id) }

        // Then
        assertEquals(listOf(root, form), backStack.entries)
    }

    /** 驗證同一層移除兩次時，第二次不會移除下層的畫面 */
    @Test
    fun remove_最上層移除兩次_下層仍在() {
        // Given
        backStack.push(DETAIL_A)
        backStack.push(AppScreenKey.AISummary(requestId = 1))
        val sheetId = backStack.entries.last().id

        // When
        repeat(2) { backStack.remove(sheetId) }

        // Then
        assertEquals(listOf(AppScreenKey.OrderList, DETAIL_A), keys)
    }

    /** 驗證上面還有畫面時，第一個畫面也不能以編號移除 */
    @Test
    fun remove_第一個畫面上面還有畫面_不移除() {
        // Given
        backStack.push(DETAIL_A)
        val entries = backStack.entries

        // When
        backStack.remove(entries.first().id)

        // Then
        assertEquals(entries, backStack.entries)
    }

    /** 驗證取代最上層時是新的一層，下面的畫面不變 */
    @Test
    fun replaceTop_開著合併流程_換成新的一層() {
        // Given
        backStack.push(DETAIL_A)
        backStack.push(AppScreenKey.OrderMerge("A"))
        val previous = backStack.entries

        // When
        backStack.replaceTop(EDIT_A)

        // Then
        assertEquals(previous.dropLast(1), backStack.entries.dropLast(1))
        assertEquals(EDIT_A, backStack.entries.last().key)
        assertFalse(backStack.entries.last().id in previous.map { it.id })
    }

    /** 驗證 sheet 蓋在表單上時分頁列仍不顯示，蓋在一般畫面上時顯示 */
    @Test
    fun isShowingForm_上面還有sheet_依最近的畫面判斷() {
        // Given
        val aboveScreen = makeBackStack().apply { push(AppScreenKey.AISummary(requestId = 1)) }
        val aboveForm = makeBackStack().apply {
            push(EDIT_A)
            push(AppScreenKey.AISummary(requestId = 1))
        }

        // Then
        assertFalse(aboveScreen.isShowingForm)
        assertTrue(aboveScreen.isPresentingItem)
        assertTrue(aboveForm.isShowingForm)
        assertTrue(aboveForm.isPresentingItem)
    }

    /** 驗證內容只在記憶體的畫面不保存，之後的編號仍不重複 */
    @Test
    fun snapshot_有不能還原的畫面_不保存它() {
        // Given
        backStack.push(DETAIL_A)
        backStack.push(AppScreenKey.AISummary(requestId = 1))
        val summaryId = backStack.entries.last().id

        // When
        val restored = TabBackStack(root = AppScreenKey.OrderList, restored = backStack.snapshot())
        restored.push(DETAIL_B)

        // Then
        assertEquals(listOf(AppScreenKey.OrderList, DETAIL_A, DETAIL_B), restored.entries.map { it.key })
        assertTrue(restored.entries.last().id > summaryId)
    }

    /** 測試共用的畫面 */
    private companion object {

        /** 一筆訂單的詳情 */
        val DETAIL_A = AppScreenKey.OrderDetail("A")

        /** 另一筆訂單的詳情 */
        val DETAIL_B = AppScreenKey.OrderDetail("B")

        /** 編輯訂單的表單 */
        val EDIT_A = AppScreenKey.OrderForm(OrderFormOpening.Existing("A"))

        /**
         * 建立訂單分頁的返回堆疊
         *
         * @return 只有清單的返回堆疊
         */
        fun makeBackStack(): TabBackStack<AppScreenKey> = TabBackStack(root = AppScreenKey.OrderList, restored = null)
    }
}
