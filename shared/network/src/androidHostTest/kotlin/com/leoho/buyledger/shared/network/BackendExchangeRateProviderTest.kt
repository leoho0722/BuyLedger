package com.leoho.buyledger.shared.network

import com.leoho.buyledger.shared.capabilities.ExchangeRate
import com.leoho.buyledger.shared.capabilities.ExchangeRateResult
import com.leoho.buyledger.shared.capabilities.ExchangeRateTable
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals

/** 以契約的樣本測試 [BackendExchangeRateProvider] */
class BackendExchangeRateProviderTest {

    /** 契約的樣本檔 */
    private val contract = ContractSamples()

    /** `exchange-rates.json` 的匯率表 */
    private val table = ExchangeRateTable(
        timestampEpochMillis = 1_766_534_401_000,
        baseCurrencyCode = "TWD",
        rates = listOf(
            ExchangeRate("BTC", "0.000012"),
            ExchangeRate("JPY", "4.7123"),
            ExchangeRate("KRW", "44.0500"),
            ExchangeRate("TWD", "1"),
            ExchangeRate("USD", "0.03174"),
        ),
        source = "ExchangeRate-API",
    )

    // spectra-scenario: backend-client-access / A rate keeps its exact value
    // spectra-scenario: backend-client-access / The provider has not published new rates
    // spectra-scenario: backend-client-access / The backend has moved to another provider
    // spectra-scenario: backend-client-access / The response names no provider
    /** 驗證匯率保留原文、時間是公布的時間、來源是回應寫的那一個；沒有來源時也能使用 */
    @Test
    fun fetchLatest_契約的樣本_原樣交給共用程式碼() = runTest {
        // Given
        val sample = contract.read("exchange-rates.json")
        val bodies = mapOf(
            sample to table,
            sample.replace("ExchangeRate-API", "Another Provider") to table.copy(source = "Another Provider"),
            contract.read("exchange-rates-without-source.json") to table.copy(source = null),
        )

        // When
        val results = bodies.keys.map { fetchLatest(it) }

        // Then
        assertEquals<List<ExchangeRateResult>>(bodies.values.map(ExchangeRateResult::Success), results)
    }

    /** 驗證回應的基準幣別不同、時間換算後會超出範圍時是內容讀不懂 */
    @Test
    fun fetchLatest_內容不能使用_內容讀不懂() = runTest {
        // Given
        val sample = contract.read("exchange-rates.json")
        val bodies = listOf(
            sample.replace("\"base\": \"TWD\"", "\"base\": \"USD\""),
            sample.replace("1766534401", Long.MAX_VALUE.toString()),
            sample.replace("1766534401", Long.MIN_VALUE.toString()),
        )

        // When
        val results = bodies.map { fetchLatest(it) }

        // Then
        val expected = ExchangeRateResult.Failed(NetworkFailure.Decoding)
        assertEquals<List<ExchangeRateResult>>(List(3) { expected }, results)
    }

    /**
     * 以一個回應取得新台幣的匯率
     *
     * @param body 回應內容
     * @return 取得的結果
     */
    private suspend fun fetchLatest(body: String): ExchangeRateResult =
        BackendExchangeRateProvider(makeBackendClient(makeBackendEngine(body))).fetchLatest("TWD")
}
