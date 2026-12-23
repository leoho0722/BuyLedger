package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.data.schema.CurrencyMetadata
import kotlin.time.Instant

/** 匯率服務支援的幣別清單的快取；何時過期與如何下載由平台決定 */
public class CurrencyMetadataRepository(private val handle: DatabaseHandle) {

    /** 最後更新的時間；沒有快取時為 `null` */
    public suspend fun lastUpdatedAt(): PersistenceResult<Instant?> = handle.read { database ->
        database.lookupQueries.selectCurrencyLastUpdated().executeAsOne().max?.let(Instant::fromEpochMilliseconds)
    }

    /** 以 [codes] 取代整份快取，重複的代碼只保存一筆 */
    public suspend fun replaceAll(codes: List<CurrencyCode>, updatedAt: Instant): PersistenceResult<Unit> =
        handle.write { database ->
            database.lookupQueries.deleteCurrencies()
            codes.distinct().forEach { code ->
                database.lookupQueries.insertCurrency(CurrencyMetadata(code.rawValue, updatedAt.toEpochMilliseconds()))
            }
        }

    /** 全部幣別，依代碼排序 */
    public suspend fun fetchAll(): PersistenceResult<List<CurrencyCode>> = handle.read { database ->
        database.lookupQueries.selectCurrencyCodes().executeAsList().map(::CurrencyCode)
    }
}
