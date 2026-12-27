package com.leoho.buyledger.shared.network

import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.data.CurrencyMetadataRepository
import com.leoho.buyledger.shared.data.PersistenceResult
import kotlin.time.Instant

/** 幣別清單的快取；電腦上的測試開啟不了 Android 的資料庫，以記憶體內的實作代替 */
internal interface CurrencyCodeCache {

    /**
     * 讀取快取最後更新的時間
     *
     * @return 最後更新的時間；沒有快取時為 `null`
     */
    suspend fun lastUpdatedAt(): PersistenceResult<Instant?>

    /**
     * 讀取快取的幣別
     *
     * @return 依代碼排序的幣別；沒有快取時是空清單
     */
    suspend fun codes(): PersistenceResult<List<CurrencyCode>>

    /**
     * 取代整份快取
     *
     * @param codes 新的幣別
     * @param updatedAt 新的更新時間
     * @return 寫入的結果
     */
    suspend fun replaceAll(codes: List<CurrencyCode>, updatedAt: Instant): PersistenceResult<Unit>
}

/**
 * 保存在帳本資料庫的快取，每個成員都直接轉呼叫
 *
 * @property repository 帳本的幣別清單
 */
internal class LedgerCurrencyCodeCache(private val repository: CurrencyMetadataRepository) : CurrencyCodeCache {

    /**
     * 讀取帳本裡的更新時間
     *
     * @return 最後更新的時間；沒有快取時為 `null`
     */
    override suspend fun lastUpdatedAt(): PersistenceResult<Instant?> = repository.lastUpdatedAt()

    /**
     * 讀取帳本裡的幣別
     *
     * @return 依代碼排序的幣別；沒有快取時是空清單
     */
    override suspend fun codes(): PersistenceResult<List<CurrencyCode>> = repository.fetchAll()

    /**
     * 取代帳本裡的整份快取
     *
     * @param codes 新的幣別
     * @param updatedAt 新的更新時間
     * @return 寫入的結果
     */
    override suspend fun replaceAll(codes: List<CurrencyCode>, updatedAt: Instant): PersistenceResult<Unit> =
        repository.replaceAll(codes, updatedAt)
}
