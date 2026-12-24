package com.leoho.buyledger.shared.presentation

import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.PersistenceResult

/**
 * 訂閱一種帳本查詢直到 Store 關閉，每次讀取的結果回報成一個意圖
 *
 * @param T 查詢讀到的內容型別
 * @param I 意圖的型別
 * @param key 訂閱的鍵
 * @param source 要訂閱的查詢
 * @param loadFailed 讀取失敗時要處理的意圖
 * @param received 由讀到的內容建立意圖
 * @return 訂閱的副作用
 */
internal fun <T : Any, I : Any> observeLedger(
    key: EffectKey,
    source: LedgerQuerySource<T>,
    loadFailed: I,
    received: (T) -> I,
): Effect<I> = Effect.Run<I>(key = key, cancelInFlight = false, failureIntent = loadFailed) {
    source.results.collect { result ->
        when (val content = result.content) {
            is PersistenceResult.Success -> emit(received(content.value))
            is PersistenceResult.Failure -> {
                // 只記失敗的種類，失敗的內容可能帶有名稱
                reportLoadFailure("${content.failure::class.simpleName}")
                emit(loadFailed)
            }
        }
    }
}

/**
 * 要求帳本查詢重新讀取，結果由訂閱收到
 *
 * @param I 意圖的型別
 * @param key 副作用的鍵
 * @param sources 要重新讀取的查詢
 * @param loadFailed 無法要求時要處理的意圖
 * @return 重新讀取的副作用
 */
internal fun <I : Any> reloadLedger(
    key: EffectKey,
    sources: List<LedgerQuerySource<*>>,
    loadFailed: I,
): Effect<I> = Effect.Run<I>(key = key, cancelInFlight = false, failureIntent = loadFailed) {
    sources.forEach { it.reload() }
}
