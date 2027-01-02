package com.leoho.buyledger.shared.network

import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.CurrencyRefreshResult
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import kotlin.time.Clock
import kotlin.time.Duration.Companion.seconds

/**
 * 由後端取得幣別清單，並保存在本機
 *
 * 只有拿到非空的清單才替換快取，規則見 `shared/CLAUDE.md`「幣別清單」
 *
 * @property client 呼叫後端的用戶端
 * @property cache 幣別清單的快取
 * @property clock 目前的時間，判斷快取是否過期
 * @property reportFailure 記錄快取讀寫失敗的原因
 */
internal class BackendCurrencyCatalogProvider(
    private val client: BackendClient,
    private val cache: CurrencyCodeCache,
    private val clock: Clock,
    private val reportFailure: (PersistenceFailure) -> Unit,
) : CurrencyCatalogProvider {

    /**
     * 讀取快取的幣別清單，不論是否過期
     *
     * @return 依代碼排序的幣別代碼；沒有快取或讀取失敗時是空清單
     */
    override suspend fun cachedCodes(): List<String> = when (val stored = cache.codes()) {
        is PersistenceResult.Success -> stored.value.map { it.storedValue }

        is PersistenceResult.Failure -> {
            reportFailure(stored.failure)
            emptyList()
        }
    }

    /**
     * 快取過期或不存在時重新取得清單；讀不到快取時不送出請求
     *
     * @param maxAgeSeconds 快取超過幾秒視為過期
     * @return 刷新的結果
     */
    override suspend fun refreshIfStale(maxAgeSeconds: Long): CurrencyRefreshResult {
        val updatedAt = when (val stored = cache.lastUpdatedAt()) {
            is PersistenceResult.Success -> stored.value
            is PersistenceResult.Failure -> return storageFailed(stored.failure)
        }
        if (updatedAt != null && clock.now() - updatedAt < maxAgeSeconds.seconds) {
            return CurrencyRefreshResult.StillFresh
        }
        return when (val result = client.load(BackendRoute.Currencies, BackendResponseDecoder::currencies)) {
            is BackendResult.Failed -> CurrencyRefreshResult.NetworkFailed(result.failure)
            is BackendResult.Success -> save(result.value.codes)
        }
    }

    /**
     * 以新的清單取代快取
     *
     * @param codes 後端回傳的幣別代碼
     * @return 刷新的結果；清單是空的時不寫入
     */
    private suspend fun save(codes: List<String>): CurrencyRefreshResult {
        if (codes.isEmpty()) return CurrencyRefreshResult.EmptyResponse
        return when (val written = cache.replaceAll(codes.map(::CurrencyCode), updatedAt = clock.now())) {
            is PersistenceResult.Success -> CurrencyRefreshResult.Refreshed
            is PersistenceResult.Failure -> storageFailed(written.failure)
        }
    }

    /**
     * 記錄快取讀寫失敗
     *
     * @param failure 失敗的原因
     * @return 回報給呼叫端的結果
     */
    private fun storageFailed(failure: PersistenceFailure): CurrencyRefreshResult {
        reportFailure(failure)
        return CurrencyRefreshResult.StorageFailed
    }
}
