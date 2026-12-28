package com.leoho.buyledger.testing

import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.atomic.AtomicReference
import kotlinx.coroutines.CompletableDeferred

/** 測試決定何時放行的關卡；替身在回覆之前呼叫 [await]，就能停在載入中或寫入中的畫面 */
class TestGate {

    /** 關上時等待的人共用的訊號；開著時為 `null` */
    private val holding = AtomicReference<CompletableDeferred<Unit>?>(null)

    /** 正在等待的數量 */
    private val waiting = AtomicInteger()

    /** 目前停在關卡的數量，用來確認工作已經開始 */
    val waitingCount: Int
        get() = waiting.get()

    /** 關上，之後呼叫 [await] 的人都要等 */
    fun hold() {
        holding.compareAndSet(null, CompletableDeferred())
    }

    /** 放行正在等待的人，之後不再等待，直到再次關上 */
    fun release() {
        holding.getAndSet(null)?.complete(Unit)
    }

    /** 關上時等到放行，開著時立刻返回 */
    suspend fun await() {
        val signal = holding.get() ?: return
        waiting.incrementAndGet()
        try {
            signal.await()
        } finally {
            waiting.decrementAndGet()
        }
    }
}
