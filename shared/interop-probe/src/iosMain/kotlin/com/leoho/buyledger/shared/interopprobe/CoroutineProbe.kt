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

    private val hasStartedWaiting = CompletableDeferred<Unit>()
    private val hasStoppedWaiting = CompletableDeferred<Unit>()
    private val hasStoppedTicking = CompletableDeferred<Unit>()
    private val outputChannel = Channel<Int>(Channel.UNLIMITED)
    private val mutableState = MutableStateFlow(0)

    /** 目前的值與之後的變化 */
    public val state: StateFlow<Int> = mutableState.asStateFlow()

    /** 暫停一次後拋出訊息為 [message] 的例外 */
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

    /** 不會自己結束的串流 */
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

    /** 送出一個值之後拋出訊息為 [message] 的例外 */
    public fun failingFlow(message: String): Flow<Int> = flow {
        emit(1)
        error(message)
    }

    /** 由 [sendOutputs] 送出的值；每個值只會被收到一次 */
    public fun outputs(): Flow<Int> = outputChannel.receiveAsFlow()

    /** 送出從 [first] 到 [last] 的值 */
    public fun sendOutputs(first: Int, last: Int) {
        (first..last).forEach { outputChannel.trySend(it) }
    }

    /** 不再送出，[outputs] 送完剩下的值後結束 */
    public fun finishOutputs() {
        outputChannel.close()
    }

    /** 更新 [state] */
    public fun updateState(value: Int) {
        mutableState.value = value
    }
}
