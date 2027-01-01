@file:OptIn(LedgerAssemblyApi::class)

package com.leoho.buyledger.ui.navigation

import com.leoho.buyledger.shared.data.LedgerAssemblyApi
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreFaultReporter
import com.leoho.buyledger.shared.presentation.StoreRuntime
import kotlinx.coroutines.test.StandardTestDispatcher

/**
 * 狀態與輸出都由測試決定的共用 Store，用來測試使用它的一方
 *
 * @param S 狀態的型別
 * @param I 意圖的型別
 * @param O 輸出的型別
 * @property initialState 一開始的狀態
 * @property trigger 任意一個意圖，用來讓 [store] 接受測試指定的狀態與輸出，不會記錄在 [received]
 * @property onReceive 收到意圖時呼叫，用來記錄幾個 Store 之間的先後
 */
internal class MockStore<S : Any, I : Any, O : Any>(
    private val initialState: S,
    private val trigger: I,
    private val onReceive: (I) -> Unit = {},
) {

    /** 收到的意圖，依收到的順序 */
    val received = mutableListOf<I>()

    /** 收到意圖之後的狀態；預設不改變 */
    var respond: (S, I) -> S = { state, _ -> state }

    /** 下一個意圖的結果；`null` 時由 [respond] 決定 */
    private var scripted: Next<S, I, O>? = null

    /** 交給受測對象的 Store */
    val store: Store<S, I, O> = Store(ScriptedReducer(), makeStoreRuntime())

    /** [store] 是否已經關閉 */
    val isClosed: Boolean
        get() = !process(Next(store.state.value))

    /**
     * 送出輸出，等受測對象取走
     *
     * @param outputs 依序送出的輸出
     * @param state 送出時的狀態；沒有指定時不改變
     */
    fun emit(vararg outputs: O, state: S = store.state.value) {
        check(process(Next(state, outputs = outputs.toList()))) { "Store 已經關閉" }
    }

    /**
     * 改變狀態，不送出輸出
     *
     * @param state 新的狀態
     */
    fun update(state: S) {
        check(process(Next(state))) { "Store 已經關閉" }
    }

    /**
     * 讓 [store] 接受一個指定的結果
     *
     * @param next 新的狀態與輸出
     * @return 有沒有接受；關閉之後為 `false`
     */
    private fun process(next: Next<S, I, O>): Boolean {
        scripted = next
        store.send(trigger)
        return (scripted == null).also { scripted = null }
    }

    /** 回傳測試指定的結果，沒有指定時記錄收到的意圖 */
    private inner class ScriptedReducer : Reducer<S, I, O> {

        /**
         * 一開始的狀態
         *
         * @return 測試指定的狀態
         */
        override fun initialState(): S = initialState

        /**
         * 處理一個意圖
         *
         * @param state 目前的狀態
         * @param intent 要處理的意圖
         * @return 測試指定的結果，或 [respond] 決定的狀態
         */
        override fun reduce(state: S, intent: I): Next<S, I, O> {
            val next = scripted
            if (next != null) {
                scripted = null
                return next
            }
            received += intent
            onReceive(intent)
            return Next(respond(state, intent))
        }
    }
}

/**
 * 建立單元測試使用的執行環境，測試執行緒就是主執行緒
 *
 * @param isMainThread 目前是不是主執行緒，Store 每次使用時都會確認
 * @return 不回報錯誤的執行環境；副作用不會自己開始
 */
internal fun makeStoreRuntime(isMainThread: () -> Boolean = { true }): StoreRuntime {
    val dispatcher = StandardTestDispatcher()
    return StoreRuntime(
        mainDispatcher = dispatcher,
        computeDispatcher = dispatcher,
        isMainThread = isMainThread,
        faultReporter = object : StoreFaultReporter {
            override fun report(kind: StoreFaultKind, detail: String) = Unit
        },
    )
}
