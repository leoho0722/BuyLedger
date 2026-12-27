@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.capabilities

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext

/** 測試 [fetchLatestOrFailure] 交付平台的匯率結果 */
class ExchangeRateProviderTest {

    /** 平台回傳的匯率表 */
    private val table = ExchangeRateTable(
        timestampEpochMillis = 1_000,
        baseCurrencyCode = "TWD",
        rates = listOf(ExchangeRate(currencyCode = "JPY", rate = "4.7123")),
        source = "ExchangeRate-API",
    )

    /** 驗證回傳平台的匯率表，基準幣別原樣交給平台 */
    @Test
    fun fetchLatestOrFailure_取得成功_回傳匯率表() = runTest {
        // Given
        val requestedBases = mutableListOf<String>()
        val provider = FakeExchangeRateProvider { base ->
            requestedBases += base
            ExchangeRateResult.Success(table)
        }

        // When
        val result = provider.fetchLatestOrFailure("TWD")

        // Then
        assertEquals(ExchangeRateResult.Success(table), result)
        assertEquals(listOf("TWD"), requestedBases)
    }

    /** 驗證平台回報的每種失敗類別原樣回傳 */
    @Test
    fun fetchLatestOrFailure_平台回報失敗_原樣回傳() = runTest {
        val failures = listOf(
            NetworkFailure.Transport,
            NetworkFailure.Http(statusCode = 500),
            NetworkFailure.Decoding,
            NetworkFailure.Api(code = "unsupported-code"),
            NetworkFailure.QuotaExceeded,
            NetworkFailure.InvalidKey,
            NetworkFailure.PermissionDenied,
            NetworkFailure.AppVerificationFailed,
        )
        for (failure in failures) {
            // Given
            val provider = FakeExchangeRateProvider { ExchangeRateResult.Failed(failure) }

            // When
            val result = provider.fetchLatestOrFailure("TWD")

            // Then
            assertEquals(ExchangeRateResult.Failed(failure), result)
        }
    }

    // spectra-scenario: network-error-handling / A platform implementation raises an unexpected error
    /** 驗證平台丟出錯誤或自行丟出取消時回傳無法分類的失敗 */
    @Test
    fun fetchLatestOrFailure_平台丟出錯誤_回傳無法分類() = runTest {
        for (error in listOf(IllegalStateException("error"), CancellationException("cancelled"))) {
            // Given
            val provider = FakeExchangeRateProvider { throw error }

            // When
            val result = provider.fetchLatestOrFailure("TWD")

            // Then
            assertEquals(ExchangeRateResult.Failed(NetworkFailure.Unclassified), result)
        }
    }

    /** 驗證呼叫端取消時平台收到取消，呼叫端不會收到失敗結果 */
    @Test
    fun fetchLatestOrFailure_呼叫端取消_平台收到取消() = runTest {
        // Given
        var isCancelled = false
        var result: ExchangeRateResult? = null
        val provider = FakeExchangeRateProvider {
            try {
                awaitCancellation()
            } finally {
                isCancelled = true
            }
        }
        val job = launch { result = provider.fetchLatestOrFailure("TWD") }
        runCurrent()

        // When
        job.cancelAndJoin()

        // Then
        assertTrue(isCancelled)
        assertNull(result)
    }

    /** 驗證取消之後平台才回傳的結果不交給呼叫端 */
    @Test
    fun fetchLatestOrFailure_取消之後平台才回傳_丟棄結果() = runTest {
        // Given
        val release = CompletableDeferred<Unit>()
        var result: ExchangeRateResult? = null
        val provider = FakeExchangeRateProvider {
            withContext(NonCancellable) { release.await() }
            ExchangeRateResult.Success(table)
        }
        val job = launch { result = provider.fetchLatestOrFailure("TWD") }
        runCurrent()

        // When
        job.cancel()
        release.complete(Unit)
        job.join()

        // Then
        assertNull(result)
    }

    /**
     * 依腳本回應的匯率平台
     *
     * @property script 收到要求時執行的內容
     */
    private class FakeExchangeRateProvider(
        private val script: suspend (String) -> ExchangeRateResult,
    ) : ExchangeRateProvider {

        /**
         * 執行腳本
         *
         * @param baseCurrencyCode 基準幣別代碼
         * @return 腳本的結果
         */
        override suspend fun fetchLatest(baseCurrencyCode: String): ExchangeRateResult = script(baseCurrencyCode)
    }
}
