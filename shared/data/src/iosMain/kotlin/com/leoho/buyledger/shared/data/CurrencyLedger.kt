package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.CurrencyCode
import kotlin.time.Instant

/**
 * 交給平台的幣別清單快取讀寫；何時過期與如何下載由平台決定
 *
 * @param handle 共用資料庫
 */
public class CurrencyLedger internal constructor(handle: DatabaseHandle) {

    /** 幣別清單快取的讀寫 */
    private val repository = CurrencyMetadataRepository(handle)

    /**
     * 整份快取與更新時間
     *
     * @return 依代碼排序的快取；沒有快取時代碼是空清單、時間為 `null`
     */
    public suspend fun fetch(): CurrenciesReadResult {
        // 先讀時間：兩次讀取之間換了快取時，舊的時間只會讓平台再更新一次
        val read = repository.lastUpdatedAt().flatMapSuccess { updatedAt ->
            repository.fetchAll().mapSuccess(PersistenceFailure::FetchFailed) { codes ->
                CurrenciesReadResult.Loaded(codes.map { it.storedValue }, updatedAt?.toEpochMilliseconds())
            }
        }
        return when (read) {
            is PersistenceResult.Success -> read.value
            is PersistenceResult.Failure -> CurrenciesReadResult.Failed(read.failure.toLedgerFailure())
        }
    }

    /**
     * 以 [codes] 取代整份快取
     *
     * @param codes 幣別代碼；重複的只保存一筆
     * @param updatedAtEpochMillis 更新的時間 (epoch 毫秒)
     * @return 寫入的結果
     */
    public suspend fun replaceAll(codes: List<String>, updatedAtEpochMillis: Long): LedgerWriteResult =
        repository.replaceAll(codes.map(::CurrencyCode), Instant.fromEpochMilliseconds(updatedAtEpochMillis))
            .toLedgerWriteResult()
}

/**
 * 建立 [CurrencyLedger]；不寫成公開的建構式，Swift 才不會看到資料庫的型別
 *
 * @param handle 共用資料庫
 * @return 使用 [handle] 的入口
 */
public fun makeCurrencyLedger(handle: DatabaseHandle): CurrencyLedger = CurrencyLedger(handle)

/** 讀取幣別清單快取的結果 */
public sealed interface CurrenciesReadResult {

    /**
     * 讀取成功
     *
     * @property codes 幣別代碼，依代碼排序；沒有快取時是空清單
     * @property updatedAtEpochMillis 最後更新的時間 (epoch 毫秒)；沒有快取時為 `null`
     */
    public data class Loaded(
        val codes: List<String>,
        val updatedAtEpochMillis: Long?,
    ) : CurrenciesReadResult

    /**
     * 讀取失敗
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : CurrenciesReadResult
}
