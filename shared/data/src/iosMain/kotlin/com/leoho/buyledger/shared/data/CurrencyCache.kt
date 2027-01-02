package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.CurrencyCode
import kotlin.time.Instant

/**
 * 交給平台的幣別清單快取讀寫；何時過期與如何下載由平台決定
 *
 * @param handle 共用資料庫
 */
public class CurrencyCache internal constructor(handle: DatabaseHandle) {

    /** 幣別清單快取的讀寫 */
    private val repository = CurrencyMetadataRepository(handle)

    /**
     * 整份快取與更新時間
     *
     * @return 依代碼排序的快取；沒有快取時代碼是空清單、時間為 `null`
     */
    public suspend fun fetch(): CurrencyCacheReadResult {
        // 先讀時間：兩次讀取之間換了快取時，舊的時間只會讓平台再更新一次
        val read = repository.lastUpdatedAt().flatMapSuccess { updatedAt ->
            repository.fetchAll().mapSuccess(PersistenceFailure::FetchFailed) { codes ->
                CurrencyCacheReadResult.Loaded(codes.map { it.storedValue }, updatedAt?.toEpochMilliseconds())
            }
        }
        return when (read) {
            is PersistenceResult.Success -> read.value
            is PersistenceResult.Failure -> CurrencyCacheReadResult.Failed(read.failure.toLedgerFailure())
        }
    }

    /**
     * 以 [codes] 取代整份快取
     *
     * @param codes 幣別代碼；重複的只保存一筆
     * @param updatedAtEpochMillis 更新的時間 (epoch 毫秒)
     * @return 寫入的結果
     */
    public suspend fun replaceAll(codes: List<String>, updatedAtEpochMillis: Long): LedgerWriteResult = repository
        .replaceAll(codes.map(::CurrencyCode), Instant.fromEpochMilliseconds(updatedAtEpochMillis))
        .toLedgerWriteResult()
}

/**
 * 建立 [CurrencyCache]；不寫成公開的建構式，Swift 才不會看到資料庫的型別
 *
 * @param handle 共用資料庫
 * @return 使用 [handle] 的入口
 */
public fun makeCurrencyCache(handle: DatabaseHandle): CurrencyCache = CurrencyCache(handle)

/** 讀取幣別清單快取的結果 */
public sealed interface CurrencyCacheReadResult {

    /**
     * 讀取成功
     *
     * @property codes 幣別代碼，依代碼排序；沒有快取時是空清單
     * @property updatedAtEpochMillis 最後更新的時間 (epoch 毫秒)；沒有快取時為 `null`
     */
    public data class Loaded(val codes: List<String>, val updatedAtEpochMillis: Long?) : CurrencyCacheReadResult

    /**
     * 讀取失敗
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : CurrencyCacheReadResult
}

/**
 * 串接下一個可能失敗的操作
 *
 * @param T 原本內容的型別
 * @param R 下一個操作的內容型別
 * @param transform 成功時以內容執行的操作
 * @return 成功時是 [transform] 的結果，失敗時是原本的失敗原因
 */
private inline fun <T, R> PersistenceResult<T>.flatMapSuccess(
    transform: (T) -> PersistenceResult<R>,
): PersistenceResult<R> = when (this) {
    is PersistenceResult.Success -> transform(value)
    is PersistenceResult.Failure -> PersistenceResult.Failure(failure)
}

/**
 * 成功時轉換內容，轉換丟出的例外轉成失敗
 *
 * @param T 原本內容的型別
 * @param R 轉換後內容的型別
 * @param makeFailure 不是 [PersistenceFailureException] 的例外對應的失敗原因
 * @param transform 轉換內容的函式
 * @return 轉換後的內容；原本就失敗時是原本的失敗原因
 */
private inline fun <T, R> PersistenceResult<T>.mapSuccess(
    makeFailure: (Throwable) -> PersistenceFailure,
    transform: (T) -> R,
): PersistenceResult<R> = flatMapSuccess { catchingFailure(makeFailure) { transform(it) } }
