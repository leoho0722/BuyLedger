package com.leoho.buyledger.testing

import kotlin.coroutines.CoroutineContext
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Runnable

/**
 * 可以暫停的派送器，用來停在讀寫檔案的當下
 *
 * @property target 實際執行工作的派送器
 */
class GateDispatcher(private val target: CoroutineDispatcher) : CoroutineDispatcher() {

    /** 暫停期間收到的工作；讀寫都要鎖住它 */
    private val heldTasks = mutableListOf<Pair<CoroutineContext, Runnable>>()

    /** 是否暫停；讀寫都要鎖住 [heldTasks] */
    private var isHolding = false

    /** 暫停期間收到的工作數量 */
    val heldCount: Int
        get() = synchronized(heldTasks) { heldTasks.size }

    /** 開始暫停，之後收到的工作先留著 */
    fun hold() {
        synchronized(heldTasks) { isHolding = true }
    }

    /** 結束暫停，依序執行留著的工作 */
    fun release() {
        val tasks = synchronized(heldTasks) {
            isHolding = false
            heldTasks.toList().also { heldTasks.clear() }
        }
        tasks.forEach { (context, block) -> target.dispatch(context, block) }
    }

    /**
     * 執行或留下一個工作
     *
     * @param context 工作的 context
     * @param block 要執行的工作
     */
    override fun dispatch(context: CoroutineContext, block: Runnable) {
        val isHeld = synchronized(heldTasks) {
            if (isHolding) heldTasks += context to block
            isHolding
        }
        if (!isHeld) target.dispatch(context, block)
    }
}
