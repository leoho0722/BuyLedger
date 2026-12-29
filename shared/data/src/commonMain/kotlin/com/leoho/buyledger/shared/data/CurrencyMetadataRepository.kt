package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.data.schema.CurrencyMetadata
import kotlin.time.Instant

/**
 * 匯率服務支援的幣別清單的快取；何時過期與如何下載由平台決定
 *
 * @property handle 共用資料庫連線的擁有者
 */
public class CurrencyMetadataRepository(private val handle: DatabaseHandle) {

    /**
     * 讀取快取最後更新的時間
     *
     * @return 最後更新的時間；沒有快取時為 `null`
     */
    public suspend fun lastUpdatedAt(): PersistenceResult<Instant?> = handle.read { database ->
        database.lookupQueries
            .selectCurrencyLastUpdated()
            .executeAsOne()
            .max
            ?.let(Instant::fromEpochMilliseconds)
    }

    /**
     * 以 [codes] 取代整份快取，重複的代碼只保存一筆
     *
     * [codes] 是空清單時只清掉快取，之後 [lastUpdatedAt] 讀到 `null`
     *
     * @param codes 匯率服務支援的幣別
     * @param updatedAt 這份清單的更新時間，保存到毫秒
     * @return 寫入的結果
     */
    public suspend fun replaceAll(codes: List<CurrencyCode>, updatedAt: Instant): PersistenceResult<Unit> =
        handle.write { database ->
            database.lookupQueries.deleteCurrencies()
            codes.distinct().forEach { code ->
                database.lookupQueries.insertCurrency(
                    CurrencyMetadata(code.storedValue, updatedAt.toEpochMilliseconds()),
                )
            }
        }

    /**
     * 讀取快取的幣別
     *
     * @return 全部幣別，依代碼排序；沒有快取時是空清單
     */
    public suspend fun fetchAll(): PersistenceResult<List<CurrencyCode>> = handle.read { database ->
        database.lookupQueries
            .selectCurrencyCodes()
            .executeAsList()
            .map(::CurrencyCode)
    }
}
