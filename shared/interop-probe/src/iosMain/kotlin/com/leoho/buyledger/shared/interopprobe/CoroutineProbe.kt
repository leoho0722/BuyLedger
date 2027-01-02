package com.leoho.buyledger.shared.interopprobe

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.receiveAsFlow

/** 例外、取消與串流的行為 */
public class CoroutineProbe {

    /** [waitUntilCancelled] 開始執行時完成 */
    private val hasStartedWaiting = CompletableDeferred<Unit>()

    /** [waitUntilCancelled] 收到取消而結束時完成 */
    private val hasStoppedWaiting = CompletableDeferred<Unit>()

    /** [ticks] 的收集停止時完成 */
    private val hasStoppedTicking = CompletableDeferred<Unit>()

    /** [outputs] 的來源，緩衝沒有上限 */
    private val outputChannel = Channel<Int>(Channel.UNLIMITED)

    /** [state] 的可變來源 */
    private val mutableState = MutableStateFlow(0)

    /** 目前的值與之後的變化 */
    public val state: StateFlow<Int> = mutableState.asStateFlow()

    /**
     * 暫停一次後拋出例外
     *
     * @param message 例外的訊息
     * @return 不會回傳
     * @throws IllegalStateException 一定拋出
     */
    public suspend fun fail(message: String): String {
        delay(1)
        error(message)
    }

    /** 一直等到被取消 */
    public suspend fun waitUntilCancelled() {
        hasStartedWaiting.complete(Unit)
        try {
            awaitCancellation()
        } finally {
            hasStoppedWaiting.complete(Unit)
        }
    }

    /** 等到 [waitUntilCancelled] 開始執行 */
    public suspend fun awaitWaitingStarted() {
        hasStartedWaiting.await()
    }

    /** 等到 [waitUntilCancelled] 收到取消 */
    public suspend fun awaitWaitingStopped() {
        hasStoppedWaiting.await()
    }

    /**
     * 不會自己結束的串流
     *
     * @return 從 0 開始遞增的整數串流，每送出一個值後暫停 1 毫秒
     */
    public fun ticks(): Flow<Int> = flow {
        try {
            var value = 0
            while (true) {
                emit(value++)
                delay(1)
            }
        } finally {
            hasStoppedTicking.complete(Unit)
        }
    }

    /** 等到 [ticks] 的收集停止 */
    public suspend fun awaitTicksStopped() {
        hasStoppedTicking.await()
    }

    /**
     * 中途失敗的串流
     *
     * @param message 例外的訊息
     * @return 送出 1 之後失敗的串流
     * @throws IllegalStateException 收集回傳的串流時，在送出值之後拋出；呼叫這個函式時不會拋出
     */
    public fun failingFlow(message: String): Flow<Int> = flow {
        emit(1)
        error(message)
    }

    /**
     * 由 [sendOutputs] 送出的值；每個值只會被收到一次
     *
     * @return 依送出順序收到值的串流，呼叫 [finishOutputs] 之前不會結束
     */
    public fun outputs(): Flow<Int> = outputChannel.receiveAsFlow()

    /**
     * 依序送出一段整數給 [outputs]
     *
     * [finishOutputs] 之後呼叫沒有作用
     *
     * @param first 第一個值
     * @param last 最後一個值 (含)；小於 [first] 時不送出任何值
     */
    public fun sendOutputs(first: Int, last: Int) {
        (first..last).forEach { outputChannel.trySend(it) }
    }

    /** 不再送出，[outputs] 送完剩下的值後結束 */
    public fun finishOutputs() {
        outputChannel.close()
    }

    /**
     * 更新 [state]
     *
     * @param value 新的值
     */
    public fun updateState(value: Int) {
        mutableState.value = value
    }
}
