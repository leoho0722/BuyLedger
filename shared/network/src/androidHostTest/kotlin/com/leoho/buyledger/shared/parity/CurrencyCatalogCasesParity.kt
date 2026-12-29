package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.capabilities.CurrencyRefreshResult
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.network.BackendCurrencyCatalogProvider
import com.leoho.buyledger.shared.network.FakeCurrencyCodeCache
import com.leoho.buyledger.shared.network.makeBackendClient
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlin.time.Clock
import kotlin.time.Instant

/** 幣別清單快取的案例表：每一列是快取、時間與後端的回應，結果是刷新的結果與之後的快取 */
internal object CurrencyCatalogCasesParity :
    SuspendingParitySubject<CurrencyCatalogCasesParity.Input, CurrencyCatalogCasesParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    /**
     * 放入快取、刷新，再讀回快取
     *
     * @param input 案例輸入
     * @return 刷新的結果與刷新後的快取
     */
    override suspend fun compute(input: Input): Expected {
        val backend = ParityBackend.answering(input.response)
        val cache = FakeCurrencyCodeCache(
            stored = input.cachedCodes.orEmpty(),
            updatedAt = input.cachedAtEpochMillis?.let(Instant::fromEpochMilliseconds),
        )
        val provider = BackendCurrencyCatalogProvider(
            client = makeBackendClient(backend.engine),
            cache = cache,
            clock = FixedClock(Instant.fromEpochMilliseconds(input.nowEpochMillis)),
            reportFailure = {},
        )
        when (input.storageFailure) {
            StorageFailure.READ -> cache.readFailure = PersistenceFailure.DatabaseUnavailable
            StorageFailure.WRITE -> cache.writeFailure = PersistenceFailure.DatabaseUnavailable
            null -> Unit
        }
        val result = provider.refreshIfStale(input.maxAgeSeconds)
        cache.readFailure = null

        return Expected(
            outcome = outcome(result),
            failure = (result as? CurrencyRefreshResult.NetworkFailed)?.let { ParityNetworkFailure.of(it.failure) },
            codes = provider.cachedCodes(),
            updatedAtEpochMillis = cache.updatedAt?.toEpochMilliseconds(),
            requestCount = backend.requestCount,
        )
    }

    /**
     * 把刷新的結果寫成案例表的名稱
     *
     * @param result 刷新的結果
     * @return 案例表的結果
     */
    private fun outcome(result: CurrencyRefreshResult): Outcome = when (result) {
        CurrencyRefreshResult.Refreshed -> Outcome.REFRESHED
        CurrencyRefreshResult.StillFresh -> Outcome.STILL_FRESH
        is CurrencyRefreshResult.NetworkFailed -> Outcome.NETWORK_FAILED
        CurrencyRefreshResult.EmptyResponse -> Outcome.EMPTY_RESPONSE
        CurrencyRefreshResult.StorageFailed -> Outcome.STORAGE_FAILED
    }

    /**
     * 不會前進的時鐘
     *
     * @property instant 案例的目前時間
     */
    private class FixedClock(private val instant: Instant) : Clock {

        /**
         * 讀取目前時間
         *
         * @return 建立時指定的時間
         */
        override fun now(): Instant = instant
    }

    /** 讓哪一個快取操作失敗 */
    @Serializable
    enum class StorageFailure {

        /** 讀取快取失敗 */
        @SerialName("read")
        READ,

        /** 寫入快取失敗 */
        @SerialName("write")
        WRITE,
    }

    /** 刷新的結果 */
    @Serializable
    enum class Outcome {

        /** 重新取得清單並存回快取 */
        @SerialName("refreshed")
        REFRESHED,

        /** 快取還沒過期 */
        @SerialName("stillFresh")
        STILL_FRESH,

        /** 取得清單失敗 */
        @SerialName("networkFailed")
        NETWORK_FAILED,

        /** 後端回傳空清單 */
        @SerialName("emptyResponse")
        EMPTY_RESPONSE,

        /** 快取讀取或寫入失敗 */
        @SerialName("storageFailed")
        STORAGE_FAILED,
    }

    /**
     * 案例輸入
     *
     * @property cachedCodes 刷新之前快取的幣別代碼；沒有快取時為 `null`
     * @property cachedAtEpochMillis 快取的更新時間；沒有快取時為 `null`
     * @property nowEpochMillis 目前時間
     * @property maxAgeSeconds 快取超過幾秒視為過期
     * @property response 後端對每個請求的回應；`null` 代表連線中斷
     * @property storageFailure 要讓哪一個快取操作失敗；`null` 代表都成功
     */
    @Serializable
    class Input(
        val cachedCodes: List<String>?,
        val cachedAtEpochMillis: Long?,
        val nowEpochMillis: Long,
        val maxAgeSeconds: Long,
        val response: ParityHttpResponse?,
        val storageFailure: StorageFailure?,
    )

    /**
     * 案例結果
     *
     * @property outcome 刷新的結果
     * @property failure 取得清單失敗的類別；其他結果為 `null`
     * @property codes 刷新之後讀到的幣別代碼，依交給共用程式碼的順序
     * @property updatedAtEpochMillis 刷新之後快取的更新時間；沒有快取時為 `null`
     * @property requestCount 送出請求的次數
     */
    @Serializable
    class Expected(
        val outcome: Outcome,
        val failure: ParityNetworkFailure?,
        val codes: List<String>,
        val updatedAtEpochMillis: Long?,
        val requestCount: Int,
    )
}
