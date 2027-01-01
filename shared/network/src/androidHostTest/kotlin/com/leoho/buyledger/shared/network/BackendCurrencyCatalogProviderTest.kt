package com.leoho.buyledger.shared.network

import com.leoho.buyledger.shared.capabilities.CurrencyRefreshResult
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.data.PersistenceFailure
import io.ktor.client.engine.mock.MockEngine
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Clock
import kotlin.time.Duration.Companion.days
import kotlin.time.Duration.Companion.seconds
import kotlin.time.Instant

/** 測試 [BackendCurrencyCatalogProvider] 的過期判斷與快取的保留 */
class BackendCurrencyCatalogProviderTest {

    /** 每個測試的目前時間 */
    private val now = Instant.fromEpochSeconds(1_800_000_000)

    /** 快取的有效秒數，和 App 使用的值相同 */
    private val maxAgeSeconds = 7.days.inWholeSeconds

    /** 記錄下來的快取失敗 */
    private val reported = mutableListOf<PersistenceFailure>()

    /** 驗證有效時間內與時間比現在晚的快取都不送出請求 */
    @Test
    fun refreshIfStale_快取還有效_不送出請求() = runTest {
        for (age in listOf(0.seconds, 7.days - 1.seconds, (-60).seconds)) {
            // Given
            val engine = makeBackendEngine(CURRENCIES)
            val cache = MockCurrencyCodeCache(listOf("USD"), now - age)

            // When
            val result = makeProvider(engine, cache).refreshIfStale(maxAgeSeconds)

            // Then
            assertEquals(CurrencyRefreshResult.StillFresh, result, "$age")
            assertEquals(0, engine.requestHistory.size)
            assertEquals(listOf("USD"), cache.stored)
        }
    }

    // spectra-scenario: currency-metadata-cache / A non-empty result replaces the cache
    /** 驗證沒有快取與剛好到期時取得清單並記下更新時間；讀出時依代碼排序 */
    @Test
    fun refreshIfStale_沒有快取或到期_取代快取() = runTest {
        for (updatedAt in listOf(null, now - 7.days)) {
            // Given
            val cache = MockCurrencyCodeCache(listOf("USD"), updatedAt)
            val provider = makeProvider(makeBackendEngine(CURRENCIES), cache)

            // When
            val result = provider.refreshIfStale(maxAgeSeconds)

            // Then
            assertEquals(CurrencyRefreshResult.Refreshed, result, "$updatedAt")
            assertEquals(listOf("JPY", "TWD"), provider.cachedCodes())
            assertEquals(now, cache.updatedAt)
        }
    }

    // spectra-scenario: currency-metadata-cache / An empty result preserves the existing cache
    // spectra-scenario: currency-metadata-cache / A failed refresh preserves the existing cache
    /** 驗證空清單、讀不懂與請求失敗都保留原本的快取與更新時間 */
    @Test
    fun refreshIfStale_沒有取得清單_保留快取() = runTest {
        // Given
        val engines = mapOf(
            makeBackendEngine("""{"codes":[]}""") to CurrencyRefreshResult.EmptyResponse,
            makeBackendEngine("{}") to CurrencyRefreshResult.NetworkFailed(NetworkFailure.Decoding),
            makeBackendEngine("", statusCode = 503) to CurrencyRefreshResult.NetworkFailed(NetworkFailure.Http(503)),
        )
        val updatedAt = now - 30.days

        for ((engine, expected) in engines) {
            val cache = MockCurrencyCodeCache(listOf("USD"), updatedAt)

            // When
            val result = makeProvider(engine, cache).refreshIfStale(maxAgeSeconds)

            // Then
            assertEquals(expected, result)
            assertEquals(listOf("USD") to updatedAt, cache.stored to cache.updatedAt)
        }
        assertEquals(emptyList(), reported)
    }

    /** 驗證讀不到快取時不送出請求、清單是空的，寫入失敗時保留原本的內容；兩者都記錄原因 */
    @Test
    fun refreshIfStale_快取讀寫失敗_回報並記錄() = runTest {
        // Given
        val failure = PersistenceFailure.DatabaseUnavailable
        val engine = makeBackendEngine(CURRENCIES)
        val unreadable = MockCurrencyCodeCache(listOf("USD")).apply { readFailure = failure }
        val unwritable = MockCurrencyCodeCache(listOf("USD")).apply { writeFailure = failure }

        // When
        val readResult = makeProvider(engine, unreadable).refreshIfStale(maxAgeSeconds)
        val requestCountAfterReading = engine.requestHistory.size
        val codes = makeProvider(engine, unreadable).cachedCodes()
        val writeResult = makeProvider(engine, unwritable).refreshIfStale(maxAgeSeconds)

        // Then
        assertEquals(CurrencyRefreshResult.StorageFailed, readResult)
        assertEquals(0, requestCountAfterReading)
        assertEquals(emptyList(), codes)
        assertEquals(CurrencyRefreshResult.StorageFailed, writeResult)
        assertEquals(listOf("USD"), unwritable.stored)
        assertEquals<List<PersistenceFailure>>(List(3) { failure }, reported)
    }

    /**
     * 建立以固定時間執行的能力，失敗記進 [reported]
     *
     * @param engine 模擬後端
     * @param cache 快取
     * @return 要測試的能力
     */
    private fun makeProvider(engine: MockEngine, cache: CurrencyCodeCache) = BackendCurrencyCatalogProvider(
        client = makeBackendClient(engine),
        cache = cache,
        clock = object : Clock {

            /**
             * 固定的時間
             *
             * @return [BackendCurrencyCatalogProviderTest.now]
             */
            override fun now(): Instant = this@BackendCurrencyCatalogProviderTest.now
        },
        reportFailure = reported::add,
    )

    /** 測試使用的回應 */
    private companion object {

        /** 兩個幣別、順序不是代碼順序的清單 */
        const val CURRENCIES = """{"updatedAt":1700000000,"codes":["TWD","JPY"]}"""
    }
}
