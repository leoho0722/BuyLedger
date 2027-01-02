@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.test.runTest
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.time.Clock

/** 幣別清單快取入口的測試 */
class CurrencyCacheTest {

    /** 每個測試各自的暫存目錄 */
    private val temporary = TemporaryLedger()

    /** 測試的資料庫，還沒有建立 */
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    /** 要測試的入口 */
    private val currencies = makeCurrencyCache(handle)

    /** 關閉資料庫並刪除暫存目錄 */
    @AfterTest
    fun deleteFiles() = runBlocking {
        handle.close()
        temporary.delete()
    }

    /** 驗證沒有快取時是空清單，而且沒有更新時間 */
    @Test
    fun fetch_還沒有快取_是空清單且沒有更新時間() = runTest {
        // Given
        handle.create(temporary.location)

        // When
        val result = currencies.fetch()

        // Then
        assertEquals(CurrencyCacheReadResult.Loaded(emptyList(), updatedAtEpochMillis = null), result)
    }

    /** 驗證整份取代舊的快取，讀回時依代碼排序且不重複 */
    @Test
    fun replaceAll_已有舊的快取_讀回新的代碼與時間() = runTest {
        // Given
        handle.create(temporary.location)
        currencies.replaceAll(listOf("USD", "KRW"), updatedAtEpochMillis = 2_000)

        // When
        val written = currencies.replaceAll(listOf("TWD", "JPY", "TWD"), updatedAtEpochMillis = 1_001)

        // Then
        assertEquals(LedgerWriteResult.Completed, written)
        val expected = CurrencyCacheReadResult.Loaded(listOf("JPY", "TWD"), updatedAtEpochMillis = 1_001)
        assertEquals(expected, currencies.fetch())
    }

    /** 驗證資料庫沒有開啟時回報失敗，不是空的快取 */
    @Test
    fun fetch與replaceAll_資料庫沒有開啟_回報失敗() = runTest {
        // When
        val read = currencies.fetch()
        val written = currencies.replaceAll(listOf("TWD"), updatedAtEpochMillis = 1)

        // Then
        assertIs<CurrencyCacheReadResult.Failed>(read)
        assertIs<LedgerWriteResult.Failed>(written)
    }
}
