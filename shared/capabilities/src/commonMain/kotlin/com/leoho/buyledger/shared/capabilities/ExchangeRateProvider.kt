package com.leoho.buyledger.shared.capabilities

import com.leoho.buyledger.shared.coremodel.callPlatform
import kotlin.coroutines.cancellation.CancellationException

/**
 * 一個幣別的匯率
 *
 * @property currencyCode 幣別代碼
 * @property rate 1 單位基準幣別可換多少這個幣別；回應文字的十進位字串，不經過浮點數
 */
public data class ExchangeRate(val currencyCode: String, val rate: String)

/**
 * 某個時間點以一個基準幣別表示的匯率表
 *
 * @property timestampEpochMillis 匯率的時間 (Unix 毫秒)
 * @property baseCurrencyCode 基準幣別代碼
 * @property rates 各幣別的匯率，沒有固定順序
 * @property source 匯率的來源名稱；服務沒有提供時為 `null`
 */
public data class ExchangeRateTable(
    val timestampEpochMillis: Long,
    val baseCurrencyCode: String,
    val rates: List<ExchangeRate>,
    val source: String?,
)

/** 取得匯率表的結果 */
public sealed interface ExchangeRateResult {

    /**
     * 取得成功
     *
     * @property table 匯率表
     */
    public data class Success(val table: ExchangeRateTable) : ExchangeRateResult

    /**
     * 取得失敗
     *
     * @property failure 失敗的類別
     */
    public data class Failed(val failure: NetworkFailure) : ExchangeRateResult
}

/** 平台取得匯率的能力 */
public interface ExchangeRateProvider {

    /**
     * 取得最新的匯率表
     *
     * @param baseCurrencyCode 基準幣別代碼
     * @return 匯率表或失敗的類別
     */
    public suspend fun fetchLatest(baseCurrencyCode: String): ExchangeRateResult
}

/**
 * 取得最新的匯率表，平台丟出的錯誤也轉成失敗結果
 *
 * @param baseCurrencyCode 基準幣別代碼
 * @return 匯率表或失敗的類別
 * @throws CancellationException 呼叫端被取消時
 */
public suspend fun ExchangeRateProvider.fetchLatestOrFailure(baseCurrencyCode: String): ExchangeRateResult =
    callPlatform<ExchangeRateResult>(onFailure = { ExchangeRateResult.Failed(NetworkFailure.Unclassified) }) {
        fetchLatest(baseCurrencyCode)
    }
