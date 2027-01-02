package com.leoho.buyledger.shared.coremodel

import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive

/**
 * 呼叫平台實作的 `suspend` 成員，丟出的錯誤轉成結果
 *
 * 只有自己被取消時才往外拋。自己沒有被取消卻收到取消例外時 (例如 Swift 自行丟出 `CancellationError`) 也算失敗，
 * 否則呼叫端的 coroutine 會無聲結束
 *
 * @param T 結果的型別
 * @param onFailure 把錯誤轉成結果
 * @param call 要呼叫的平台成員
 * @return [call] 的回傳值；它丟出錯誤時是 [onFailure] 的回傳值
 * @throws CancellationException 自己被取消時
 */
public suspend fun <T> callPlatform(onFailure: (Throwable) -> T, call: suspend () -> T): T = try {
    coroutineScope { call() }
} catch (error: Throwable) {
    currentCoroutineContext().ensureActive()
    onFailure(error)
}
