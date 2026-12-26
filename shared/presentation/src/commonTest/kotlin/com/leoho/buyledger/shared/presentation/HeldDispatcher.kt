package com.leoho.buyledger.shared.presentation

import kotlin.coroutines.CoroutineContext
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Runnable

/** 收下工作但不執行，由測試決定計算完成的順序 */
internal class HeldDispatcher : CoroutineDispatcher() {

    /** 依收下順序排列、還沒執行的工作 */
    private val held = mutableListOf<Runnable>()

    /** 還沒執行的工作數 */
    val heldCount: Int
        get() = held.size

    /**
     * 收下一個工作
     *
     * @param context 工作的 coroutine 環境
     * @param block 要執行的工作
     */
    override fun dispatch(context: CoroutineContext, block: Runnable) {
        held.add(block)
    }

    /** 從最後收下的工作開始全部執行 */
    fun runNewestFirst() {
        while (held.isNotEmpty()) held.removeAt(held.lastIndex).run()
    }
}
