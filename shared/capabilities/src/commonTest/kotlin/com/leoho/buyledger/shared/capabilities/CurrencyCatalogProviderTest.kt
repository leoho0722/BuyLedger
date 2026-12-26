@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.capabilities

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest

/** 測試 [cachedCodesOrEmpty] 與 [refreshIfStaleOrFailure] 交付平台的結果 */
class CurrencyCatalogProviderTest {

    /** 驗證快取的清單原樣回傳，順序不變 */
    @Test
    fun cachedCodesOrEmpty_有快取_原樣回傳() = runTest {
        // Given
        val provider = FakeCurrencyCatalogProvider(codes = { listOf("JPY", "TWD", "USD") })

        // When
        val codes = provider.cachedCodesOrEmpty()

        // Then
        assertEquals(listOf("JPY", "TWD", "USD"), codes)
    }

    /** 驗證平台丟出錯誤或自行丟出取消時當成沒有快取 */
    @Test
    fun cachedCodesOrEmpty_平台丟出錯誤_回傳空清單() = runTest {
        for (error in listOf(IllegalStateException("error"), CancellationException("cancelled"))) {
            // Given
            val provider = FakeCurrencyCatalogProvider(codes = { throw error })

            // When
            val codes = provider.cachedCodesOrEmpty()

            // Then
            assertEquals(emptyList(), codes)
        }
    }

    /** 驗證平台回報的每種結果原樣回傳，期限原樣交給平台 */
    @Test
    fun refreshIfStaleOrFailure_平台回報結果_原樣回傳() = runTest {
        val results = listOf(
            CurrencyRefreshResult.Refreshed,
            CurrencyRefreshResult.StillFresh,
            CurrencyRefreshResult.NetworkFailed(NetworkFailure.QuotaExceeded),
            CurrencyRefreshResult.EmptyResponse,
            CurrencyRefreshResult.StorageFailed,
        )
        for (expected in results) {
            // Given
            val requestedAges = mutableListOf<Long>()
            val provider = FakeCurrencyCatalogProvider { maxAgeSeconds ->
                requestedAges += maxAgeSeconds
                expected
            }

            // When
            val result = provider.refreshIfStaleOrFailure(maxAgeSeconds = 604_800)

            // Then
            assertEquals(expected, result)
            assertEquals(listOf(604_800L), requestedAges)
        }
    }

    /** 驗證平台丟出錯誤或自行丟出取消時回傳無法分類的服務錯誤 */
    @Test
    fun refreshIfStaleOrFailure_平台丟出錯誤_回傳服務錯誤() = runTest {
        for (error in listOf(IllegalStateException("error"), CancellationException("cancelled"))) {
            // Given
            val provider = FakeCurrencyCatalogProvider { throw error }

            // When
            val result = provider.refreshIfStaleOrFailure(maxAgeSeconds = 1)

            // Then
            assertEquals(CurrencyRefreshResult.NetworkFailed(NetworkFailure.Api(code = "unknown")), result)
        }
    }

    /** 驗證呼叫端取消時平台收到取消，呼叫端不會收到失敗結果 */
    @Test
    fun refreshIfStaleOrFailure_呼叫端取消_平台收到取消() = runTest {
        // Given
        var isCancelled = false
        var result: CurrencyRefreshResult? = null
        val provider = FakeCurrencyCatalogProvider {
            try {
                awaitCancellation()
            } finally {
                isCancelled = true
            }
        }
        val job = launch { result = provider.refreshIfStaleOrFailure(maxAgeSeconds = 1) }
        runCurrent()

        // When
        job.cancelAndJoin()

        // Then
        assertTrue(isCancelled)
        assertNull(result)
    }

    /**
     * 依腳本回應的幣別清單平台
     *
     * @property codes 讀取快取時執行的內容
     * @property script 要求刷新時執行的內容
     */
    private class FakeCurrencyCatalogProvider(
        private val codes: suspend () -> List<String> = { emptyList() },
        private val script: suspend (Long) -> CurrencyRefreshResult = { CurrencyRefreshResult.StillFresh },
    ) : CurrencyCatalogProvider {

        /**
         * 執行讀取快取的內容
         *
         * @return 快取的幣別代碼
         */
        override suspend fun cachedCodes(): List<String> = codes()

        /**
         * 執行腳本
         *
         * @param maxAgeSeconds 快取的期限秒數
         * @return 腳本的結果
         */
        override suspend fun refreshIfStale(maxAgeSeconds: Long): CurrencyRefreshResult = script(maxAgeSeconds)
    }
}
