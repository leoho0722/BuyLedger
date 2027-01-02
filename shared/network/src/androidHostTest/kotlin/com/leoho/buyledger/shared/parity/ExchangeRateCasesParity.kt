package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.capabilities.ExchangeRateResult
import com.leoho.buyledger.shared.capabilities.ExchangeRateTable
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.network.BackendExchangeRateProvider
import com.leoho.buyledger.shared.network.makeBackendClient
import kotlinx.serialization.Serializable

/** 匯率回應的案例表：每一列是後端的回應，結果是匯率表或失敗的類別，以及送出請求的次數 */
internal object ExchangeRateCasesParity :
    SuspendingParitySubject<ExchangeRateCasesParity.Input, ExchangeRateCasesParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    /**
     * 以交給共用程式碼的實作讀取案例的回應
     *
     * @param input 案例輸入
     * @return 匯率表或失敗的類別
     */
    override suspend fun compute(input: Input): Expected {
        val backend = ParityBackend.answering(input.response)
        val result = BackendExchangeRateProvider(makeBackendClient(backend.engine)).fetchLatest(input.baseCurrencyCode)

        return Expected(
            table = (result as? ExchangeRateResult.Success)?.let { table(it.table) },
            failure = (result as? ExchangeRateResult.Failed)?.let { ParityNetworkFailure.of(it.failure) },
            requestCount = backend.requestCount,
        )
    }

    /**
     * 把匯率表寫成案例表的欄位
     *
     * Android 保留回應的寫法，iOS 交出的沒有小數尾端的 0；共用程式碼讀成相同的數值，所以比對正規化的寫法
     *
     * @param table 能力交出的匯率表
     * @return 依幣別代碼排序的匯率表
     */
    private fun table(table: ExchangeRateTable): Table = Table(
        timestampEpochMillis = table.timestampEpochMillis,
        baseCurrencyCode = table.baseCurrencyCode,
        rates = table.rates
            .map { Rate(it.currencyCode, CanonicalDecimal.parse(it.rate)?.let(CanonicalDecimal::format) ?: it.rate) }
            .sortedBy { it.currencyCode },
        source = table.source,
    )

    /**
     * 案例輸入
     *
     * @property baseCurrencyCode 請求的基準幣別代碼
     * @property response 後端對每個請求的回應；`null` 代表連線中斷
     */
    @Serializable
    class Input(val baseCurrencyCode: String, val response: ParityHttpResponse?)

    /**
     * 一個幣別的匯率
     *
     * @property currencyCode 幣別代碼
     * @property rate 匯率的正規化十進位字串
     */
    @Serializable
    class Rate(val currencyCode: String, val rate: String)

    /**
     * 匯率表
     *
     * @property timestampEpochMillis 供應商公布匯率的時間
     * @property baseCurrencyCode 基準幣別代碼
     * @property rates 各幣別的匯率，依代碼排序
     * @property source 供應商的顯示名稱；後端沒有提供時為 `null`
     */
    @Serializable
    class Table(
        val timestampEpochMillis: Long,
        val baseCurrencyCode: String,
        val rates: List<Rate>,
        val source: String?,
    )

    /**
     * 案例結果
     *
     * @property table 取得的匯率表；失敗時為 `null`
     * @property failure 失敗的類別；成功時為 `null`
     * @property requestCount 送出請求的次數
     */
    @Serializable
    class Expected(
        val table: Table?,
        val failure: ParityNetworkFailure?,
        val requestCount: Int,
    )
}
