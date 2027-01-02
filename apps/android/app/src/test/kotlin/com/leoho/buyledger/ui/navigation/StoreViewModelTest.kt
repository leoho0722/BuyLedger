package com.leoho.buyledger.ui.navigation

import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.ViewModelStore
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.Store
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試持有共用 Store 的 ViewModel */
class StoreViewModelTest {

    /** 畫面離開時清除 ViewModel 的保存處 */
    private val viewModelStore = ViewModelStore()

    /** `Store.close()` 呼叫的次數 */
    private var closeCallCount = 0

    /** 受測的 Store，狀態是收到的意圖數 */
    private val store = Store(EchoReducer(), makeStoreRuntime(isMainThread = ::countClosing))

    /** 處理過的輸出，以及處理當時送出意圖之後的狀態 */
    private val handled = mutableListOf<Pair<String, Int>>()

    /** 驗證取走的輸出依序處理，再次通知時不重複 */
    @Test
    fun deliverOutputs_連續通知兩次_依序處理而且不重複() {
        // Given
        val model = makeViewModel()
        store.send("first")
        store.send("second")

        // When
        repeat(2) { model.deliverOutputs() }

        // Then
        assertEquals(listOf("first", "second"), handled.map { it.first })
    }

    // spectra-scenario: android-app / Leaving a screen
    // spectra-scenario: android-app / Leaving a screen with an output that was not taken
    /** 驗證畫面離開時關閉 Store 一次，還沒取走的輸出在關閉之後處理一次 */
    @Test
    fun onCleared_還有沒取走的輸出_關閉之後處理一次() {
        // Given
        makeViewModel()
        store.send("pending")

        // When
        repeat(2) { viewModelStore.clear() }
        store.send("ignored")

        // Then
        // 處理輸出時送出的意圖沒有作用，代表 Store 已經關閉
        assertEquals(listOf("pending" to 1), handled)
        assertEquals(1, store.state.value)
        assertEquals(1, closeCallCount)
    }

    /**
     * 建立受測的 ViewModel，處理輸出時會送出一個不產生輸出的意圖
     *
     * @return 由 [viewModelStore] 保存的 ViewModel
     */
    private fun makeViewModel(): StoreViewModel<Int, String, String> {
        val factory = viewModelFactory {
            initializer {
                StoreViewModel(store) { output ->
                    store.send(SILENT)
                    handled += output to store.state.value
                }
            }
        }
        @Suppress("UNCHECKED_CAST")
        return ViewModelProvider.create(viewModelStore, factory)[StoreViewModel::class]
            as StoreViewModel<Int, String, String>
    }

    /**
     * 代替執行緒的檢查：重複關閉沒有可以觀察的結果，所以在 Store 確認執行緒時計算
     *
     * @return 一律視為主執行緒
     */
    private fun countClosing(): Boolean {
        val isClosing = Thread.currentThread().stackTrace.any {
            it.className == Store::class.java.name && it.methodName == "close"
        }
        if (isClosing) closeCallCount += 1
        return true
    }

    /** 計算收到的意圖數，並把意圖原樣送出的邏輯 */
    private class EchoReducer : Reducer<Int, String, String> {

        /**
         * 還沒有收到意圖
         *
         * @return 0
         */
        override fun initialState(): Int = 0

        /**
         * 增加意圖數並送出輸出
         *
         * @param state 目前的意圖數
         * @param intent 要送出的內容；[SILENT] 不送出
         * @return 新的意圖數與輸出
         */
        override fun reduce(state: Int, intent: String): Next<Int, String, String> =
            Next(state + 1, outputs = listOf(intent).filter { it != SILENT })
    }

    /** 測試共用的意圖 */
    private companion object {

        /** 不產生輸出的意圖 */
        const val SILENT = "silent"
    }
}
