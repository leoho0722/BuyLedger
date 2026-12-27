package com.leoho.buyledger.shared.presentation.currency

import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.CurrencyRefreshResult
import kotlin.test.assertTrue
import kotlinx.coroutines.channels.Channel

/** 由測試送出快取內容的幣別清單，並記下更新的要求；還沒有內容時，讀取會一直等到測試送出為止 */
internal class FakeCurrencyCatalogProvider : CurrencyCatalogProvider {

    /** 已經送出、還沒被讀取的內容；失敗的內容會在讀取時丟出 */
    private val results = Channel<Result<List<String>>>(Channel.UNLIMITED)

    /** 讀取快取的次數 */
    var requestCount = 0
        private set

    /** 每次要求更新時的快取期限秒數，依要求的順序 */
    val refreshMaxAges: MutableList<Long> = mutableListOf()

    /** 要求更新時丟出的錯誤；`null` 時回報快取還沒過期 */
    var refreshError: Exception? = null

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
     * 記下期限，再依測試的設定回報快取還沒過期或丟出錯誤
     *
     * @param maxAgeSeconds 快取的期限秒數
     * @return [CurrencyRefreshResult.StillFresh]
     * @throws Exception 測試設定了 [refreshError] 時
     */
    override suspend fun refreshIfStale(maxAgeSeconds: Long): CurrencyRefreshResult {
        refreshMaxAges += maxAgeSeconds
        refreshError?.let { throw it }
        return CurrencyRefreshResult.StillFresh
    }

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
