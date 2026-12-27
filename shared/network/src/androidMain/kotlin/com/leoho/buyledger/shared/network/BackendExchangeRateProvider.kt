package com.leoho.buyledger.shared.network

import com.leoho.buyledger.shared.capabilities.ExchangeRate
import com.leoho.buyledger.shared.capabilities.ExchangeRateProvider
import com.leoho.buyledger.shared.capabilities.ExchangeRateResult
import com.leoho.buyledger.shared.capabilities.ExchangeRateTable
import kotlin.time.Instant

/**
 * 由後端取得匯率
 *
 * @property client 呼叫後端的用戶端
 */
internal class BackendExchangeRateProvider(private val client: BackendClient) : ExchangeRateProvider {

    /**
     * 取得最新的匯率表
     *
     * @param baseCurrencyCode 基準幣別代碼
     * @return 匯率表或失敗的類別；回應的基準幣別不同時是內容讀不懂
     */
    override suspend fun fetchLatest(baseCurrencyCode: String): ExchangeRateResult {
        val result = client.load(BackendRoute.ExchangeRates(baseCurrencyCode)) { body ->
            BackendResponseDecoder.exchangeRates(body)?.toTable(baseCurrencyCode)
        }
        return when (result) {
            is BackendResult.Success -> ExchangeRateResult.Success(result.value)
            is BackendResult.Failed -> ExchangeRateResult.Failed(result.failure)
        }
    }

    /**
     * 轉成共用程式碼使用的匯率表，匯率保留回應的原文
     *
     * @param requestedBase 請求的基準幣別代碼
     * @return 匯率表；基準幣別不同或時間超出合理範圍時為 `null`
     */
    private fun ExchangeRatesResponse.toTable(requestedBase: String): ExchangeRateTable? {
        // 單位錯誤的時間換算成毫秒時會超出 Long，要在換算之前擋下
        if (base != requestedBase || updatedAt !in validSeconds) return null
        return ExchangeRateTable(
            timestampEpochMillis = Instant.fromEpochSeconds(updatedAt).toEpochMilliseconds(),
            baseCurrencyCode = base,
            rates = rates.map { (currencyCode, rate) -> ExchangeRate(currencyCode, rate) },
            source = source,
        )
    }

    /** 可以使用的匯率時間 */
    private companion object {

        /** `Instant` 能換算成毫秒的範圍，單位是秒 */
        val validSeconds = Instant.DISTANT_PAST.epochSeconds..Instant.DISTANT_FUTURE.epochSeconds
    }
}
