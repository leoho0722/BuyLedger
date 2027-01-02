package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.CurrencyCode
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant

/** 測試 [CurrencyMetadataRepository] 的幣別快取讀寫 */
class CurrencyMetadataRepositoryTest {

    /** 驗證還沒有快取時，讀到空清單，而且沒有更新時間 */
    @Test
    fun fetchAll_還沒有快取_是空清單且沒有更新時間() = runTest {
        // Given
        val repository = CurrencyMetadataRepository(makeMemoryLedger().handle)

        // When / Then
        assertEquals(emptyList(), repository.fetchAll().valueOrFail())
        assertEquals(null, repository.lastUpdatedAt().valueOrFail())
    }

    /** 驗證已有快取時整份取代，重複的代碼只留一筆，更新時間改為這次給的時間，即使比較早 */
    @Test
    fun replaceAll_已有舊的快取_整份取代並記下更新時間() = runTest {
        // Given
        val repository = CurrencyMetadataRepository(makeMemoryLedger().handle)
        repository.replaceAll(codes("USD", "KRW"), Instant.fromEpochMilliseconds(2_000)).valueOrFail()

        // When：這次的時間比較早，看得出舊的紀錄已經不在
        repository.replaceAll(codes("TWD", "JPY", "TWD"), Instant.fromEpochMilliseconds(1_001)).valueOrFail()

        // Then
        assertEquals(codes("JPY", "TWD"), repository.fetchAll().valueOrFail())
        assertEquals(Instant.fromEpochMilliseconds(1_001), repository.lastUpdatedAt().valueOrFail())
    }

    // spectra-scenario: shared-ledger-database / Storing currency metadata
    /** 驗證寫入快取時變更序號不變，讀取帳本的畫面不會因此重新讀取 */
    @Test
    fun replaceAll_寫入快取_變更序號不變() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val initialSequence = handle.changes.sequence.value

        // When
        CurrencyMetadataRepository(handle)
            .replaceAll(codes("USD"), Instant.fromEpochMilliseconds(1))
            .valueOrFail()

        // Then
        assertEquals(initialSequence, handle.changes.sequence.value)
    }

    /**
     * 把幣別代碼轉成 [CurrencyCode]
     *
     * @param codes 幣別代碼
     * @return 依原本順序轉換的幣別
     */
    private fun codes(vararg codes: String) = codes.map(::CurrencyCode)
}
