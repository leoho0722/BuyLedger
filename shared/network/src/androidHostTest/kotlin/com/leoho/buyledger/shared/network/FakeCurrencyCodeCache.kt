package com.leoho.buyledger.shared.network

import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import kotlin.time.Instant

/**
 * 只在記憶體內的幣別清單快取
 *
 * @property stored 目前的幣別
 * @property updatedAt 目前的更新時間；沒有快取時為 `null`
 */
internal class FakeCurrencyCodeCache(
    var stored: List<String> = emptyList(),
    var updatedAt: Instant? = null,
) : CurrencyCodeCache {

    /** 讀取時回傳的失敗；`null` 時成功 */
    var readFailure: PersistenceFailure? = null

    /** 寫入時回傳的失敗；`null` 時成功 */
    var writeFailure: PersistenceFailure? = null

    /**
     * 讀取更新時間
     *
     * @return [updatedAt] 或 [readFailure]
     */
    override suspend fun lastUpdatedAt(): PersistenceResult<Instant?> =
        readFailure?.let { PersistenceResult.Failure(it) } ?: PersistenceResult.Success(updatedAt)

    /**
     * 讀取幣別
     *
     * @return 依代碼排序的 [stored] 或 [readFailure]
     */
    override suspend fun codes(): PersistenceResult<List<CurrencyCode>> =
        readFailure?.let { PersistenceResult.Failure(it) }
            ?: PersistenceResult.Success(stored.sorted().map(::CurrencyCode))

    /**
     * 取代 [stored] 與 [updatedAt]
     *
     * @param codes 新的幣別
     * @param updatedAt 新的更新時間
     * @return 成功或 [writeFailure]，失敗時不改變內容
     */
    override suspend fun replaceAll(codes: List<CurrencyCode>, updatedAt: Instant): PersistenceResult<Unit> {
        writeFailure?.let { return PersistenceResult.Failure(it) }
        stored = codes.map { it.storedValue }
        this.updatedAt = updatedAt
        return PersistenceResult.Success(Unit)
    }
}
