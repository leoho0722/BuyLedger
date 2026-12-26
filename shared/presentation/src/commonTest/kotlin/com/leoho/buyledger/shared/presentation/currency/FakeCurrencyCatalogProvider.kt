package com.leoho.buyledger.shared.presentation.currency

import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.CurrencyRefreshResult
import kotlin.test.assertTrue
import kotlinx.coroutines.channels.Channel

/** 由測試送出快取內容的幣別清單；還沒有內容時，讀取會一直等到測試送出為止 */
internal class FakeCurrencyCatalogProvider : CurrencyCatalogProvider {

    /** 已經送出、還沒被讀取的內容；失敗的內容會在讀取時丟出 */
    private val results = Channel<Result<List<String>>>(Channel.UNLIMITED)

    /** 讀取快取的次數 */
    var requestCount = 0
        private set

    /**
     * 記下次數，等到有內容時回傳
     *
     * @return 測試送出的下一份幣別代碼
     * @throws IllegalStateException 測試讓這次讀取失敗時
     */
    override suspend fun cachedCodes(): List<String> {
        requestCount += 1
        return results.receive().getOrThrow()
    }

    /**
     * 固定回報快取還沒過期；共用的畫面只讀快取
     *
     * @param maxAgeSeconds 快取的期限秒數
     * @return [CurrencyRefreshResult.StillFresh]
     */
    override suspend fun refreshIfStale(maxAgeSeconds: Long): CurrencyRefreshResult = CurrencyRefreshResult.StillFresh

    /**
     * 讓一次讀取成功
     *
     * @param codes 快取的幣別代碼
     */
    fun succeed(codes: List<String>) {
        publish(Result.success(codes))
    }

    /** 讓一次讀取丟出錯誤 */
    fun fail() {
        publish(Result.failure(IllegalStateException("讀取失敗")))
    }

    /**
     * 送出一份內容
     *
     * @param result 幣別代碼或要丟出的錯誤
     * @throws AssertionError 內容送不出去時
     */
    private fun publish(result: Result<List<String>>) {
        assertTrue(results.trySend(result).isSuccess, "內容送不出去")
    }
}
