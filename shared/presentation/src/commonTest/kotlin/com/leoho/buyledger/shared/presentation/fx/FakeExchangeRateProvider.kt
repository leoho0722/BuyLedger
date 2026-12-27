package com.leoho.buyledger.shared.presentation.fx

import com.leoho.buyledger.shared.capabilities.ExchangeRateProvider
import com.leoho.buyledger.shared.capabilities.ExchangeRateResult
import com.leoho.buyledger.shared.capabilities.ExchangeRateTable
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import kotlin.test.assertTrue
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.channels.Channel

/** 由測試送出結果的匯率來源；還沒有結果時，讀取會一直等到測試送出為止 */
internal class FakeExchangeRateProvider : ExchangeRateProvider {

    /** 已經送出、還沒被讀取的結果 */
    private val results = Channel<Result<ExchangeRateResult>>(Channel.UNLIMITED)

    /** 每次讀取要求的基準幣別代碼，依讀取的順序 */
    val requestedBaseCodes = mutableListOf<String>()

    /** 等待結果時被取消的次數 */
    var cancelledCount = 0
        private set

    /**
     * 記下基準幣別，等到有結果時回傳
     *
     * @param baseCurrencyCode 基準幣別代碼
     * @return 測試送出的下一個結果
     * @throws CancellationException 等待時被取消
     * @throws Throwable 測試以 [failUnexpectedly] 指定的錯誤
     */
    override suspend fun fetchLatest(baseCurrencyCode: String): ExchangeRateResult {
        requestedBaseCodes += baseCurrencyCode
        val result = try {
            results.receive()
        } catch (exception: CancellationException) {
            cancelledCount += 1
            throw exception
        }
        return result.getOrThrow()
    }

    /**
     * 讓一次讀取成功
     *
     * @param table 讀到的匯率表
     */
    fun succeed(table: ExchangeRateTable) {
        publish(Result.success(ExchangeRateResult.Success(table)))
    }

    /**
     * 讓一次讀取失敗
     *
     * @param failure 失敗的類別
     */
    fun fail(failure: NetworkFailure) {
        publish(Result.success(ExchangeRateResult.Failed(failure)))
    }

    /**
     * 讓一次讀取丟出約定以外的錯誤，代表平台的實作有缺陷
     *
     * @param error 平台丟出的錯誤
     */
    fun failUnexpectedly(error: Throwable) {
        publish(Result.failure(error))
    }

    /**
     * 送出一個結果
     *
     * @param result 匯率表、失敗的類別或平台丟出的錯誤
     * @throws AssertionError 結果送不出去時
     */
    private fun publish(result: Result<ExchangeRateResult>) {
        assertTrue(results.trySend(result).isSuccess, "結果送不出去")
    }
}
