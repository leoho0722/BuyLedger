@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.ui.navigation

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest

/** 測試收取共用 Store 的輸出與關閉的順序 */
class StoreHandleTest {

    /** 沒有邏輯的 Store */
    private val fake = FakeStore<Unit, Unit, String>(initialState = Unit, trigger = Unit)

    /** 處理過的輸出，以及處理當時 Store 是否已經關閉 */
    private val handled = mutableListOf<Pair<String, Boolean>>()

    /** 受測的對象 */
    private val handle = StoreHandle(fake.store) { handled += it to fake.isClosed }

    /** 驗證開始收取之前送出的輸出也會處理，每個輸出依序處理一次 */
    @Test
    fun collectOutputs_開始之前與之後都有輸出_依序各處理一次() = runTest {
        // Given
        fake.emit("before")

        // When
        backgroundScope.launch { handle.collectOutputs() }
        runCurrent()
        fake.emit("first", "second")
        runCurrent()

        // Then
        assertEquals(listOf("before", "first", "second"), handled.map { it.first })
        assertFalse(handled.any { it.second })
    }

    // spectra-scenario: android-app / Leaving a screen with an output that was not taken
    /** 驗證關閉之後才處理還沒取走的輸出，再次關閉時不重複 */
    @Test
    fun close_還有沒取走的輸出_關閉之後處理一次() {
        // Given
        fake.emit("pending")

        // When
        repeat(2) { handle.close() }

        // Then
        assertEquals(listOf("pending" to true), handled)
    }
}
