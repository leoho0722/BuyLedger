package com.leoho.buyledger.shared.presentation

import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.PersistenceResult

/**
 * 訂閱一種帳本查詢直到 Store 關閉，每次讀取的結果回報成一個意圖
 *
 * @param T 查詢讀到的內容型別
 * @param I 意圖的型別
 * @param key 訂閱的鍵
 * @param source 要訂閱的查詢
 * @param loadFailed 讀取失敗時要處理的意圖
 * @param partialFailureCodes 讀取成功的內容裡仍然失敗的部分，逐一記錄；只寫種類，不可含名稱、備註與金額
 * @param received 由讀到的內容建立意圖
 * @return 訂閱的副作用
 */
internal fun <T : Any, I : Any> observeLedger(
    key: EffectKey,
    source: LedgerQuerySource<T>,
    loadFailed: I,
    partialFailureCodes: (T) -> List<String> = { emptyList() },
    received: (T) -> I,
): Effect<I> = Effect.Run<I>(key = key, cancelInFlight = false, failureIntent = loadFailed) {
    source.results.collect { result ->
        when (val content = result.content) {
            is PersistenceResult.Success -> {
                partialFailureCodes(content.value).forEach { reportLoadFailure(it) }
                emit(received(content.value))
            }
            is PersistenceResult.Failure -> {
                // 只記失敗的種類，失敗的內容可能帶有名稱
                reportLoadFailure("${content.failure::class.simpleName}")
                emit(loadFailed)
            }
        }
    }
}

/**
 * 訂閱主檔直到 Store 關閉，每次讀取的結果回報成一個意圖
 *
 * 主檔可能只有部分種類讀取失敗，這時仍回報讀到的內容，由 reducer 保留失敗種類原本的內容
 *
 * @param I 意圖的型別
 * @param key 訂閱的鍵
 * @param source 主檔的查詢
 * @param kinds 畫面用到的種類，其他種類讀取失敗時不記錄
 * @param loadFailed 整次讀取失敗時要處理的意圖
 * @param received 由讀到的主檔建立意圖
 * @return 訂閱的副作用
 */
internal fun <I : Any> observeLookupCatalog(
    key: EffectKey,
    source: LedgerQuerySource<LookupCatalogReadResult>,
    kinds: List<LookupCatalogKind>,
    loadFailed: I,
    received: (LookupCatalogReadResult) -> I,
): Effect<I> = observeLedger<LookupCatalogReadResult, I>(
    key = key,
    source = source,
    loadFailed = loadFailed,
    partialFailureCodes = { result ->
        kinds.mapNotNull { kind -> result.failures[kind]?.let { "$kind，${it::class.simpleName}" } }
    },
    received = received,
)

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
