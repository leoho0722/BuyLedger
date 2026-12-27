package com.leoho.buyledger.ui.navigation

import com.leoho.buyledger.shared.presentation.Store
import kotlinx.coroutines.flow.StateFlow

/**
 * 一個共用 Store 與它的輸出處理；收取與關閉的順序只寫在這裡
 *
 * @param S 狀態的型別
 * @param I 意圖的型別
 * @param O 輸出的型別
 * @property store 要管理的 Store
 * @property handleOutput 處理輸出的函式；壽命比畫面長，只能使用 Coordinator，不可以使用畫面裡的物件
 */
class StoreHandle<S : Any, I : Any, O : Any>(
    private val store: Store<S, I, O>,
    private val handleOutput: (O) -> Unit,
) {

    /** 目前的狀態 */
    val state: StateFlow<S>
        get() = store.state

    /**
     * 處理一個意圖；返回時狀態已經更新，關閉後沒有作用
     *
     * @param intent 要處理的意圖
     */
    fun send(intent: I) {
        store.send(intent)
    }

    /** 取走等待中的輸出並依序處理 */
    fun deliverOutputs() {
        store.takeOutputs().forEach(handleOutput)
    }

    /** 每次有新的輸出時取走並處理，包含開始收取之前送出的；直到取消才返回 */
    suspend fun collectOutputs() {
        store.outputSequence.collect { deliverOutputs() }
    }

    /**
     * 關閉 Store，再處理還沒取走的輸出
     *
     * 關閉會丟棄輸出，所以先取走；關閉後才處理，處理時送出的意圖不會回到正在離開的 Store
     */
    fun close() {
        val outputs = store.takeOutputs()
        store.close()
        outputs.forEach(handleOutput)
    }
}
