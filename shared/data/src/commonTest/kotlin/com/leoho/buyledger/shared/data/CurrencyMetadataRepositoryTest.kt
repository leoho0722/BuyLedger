package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.CurrencyCode
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant
import kotlinx.coroutines.test.runTest

class CurrencyMetadataRepositoryTest {

    @Test
    fun fetchAll_還沒有快取_是空清單且沒有更新時間() = runTest {
        // Given
        val repository = CurrencyMetadataRepository(makeMemoryLedger().handle)

        // When / Then
        assertEquals(emptyList(), repository.fetchAll().valueOrFail())
        assertEquals(null, repository.lastUpdatedAt().valueOrFail())
    }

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

    private fun codes(vararg codes: String) = codes.map(::CurrencyCode)
}
