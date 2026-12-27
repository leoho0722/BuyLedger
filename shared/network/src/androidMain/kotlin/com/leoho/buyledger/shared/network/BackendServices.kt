package com.leoho.buyledger.shared.network

import com.leoho.buyledger.shared.capabilities.BackendAiService
import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.ExchangeRateProvider
import com.leoho.buyledger.shared.data.CurrencyMetadataRepository
import com.leoho.buyledger.shared.data.PersistenceFailure
import io.ktor.client.engine.HttpClientEngine
import kotlin.time.Clock

/**
 * 由 BuyLedger 後端提供的能力，都經過同一個用戶端
 *
 * @param httpEngine 送出請求的 engine，由呼叫端擁有；不可以跟隨轉址，也不可以記錄標頭
 * @param host 建置設定的後端主機名稱；空的或不能使用時，每個請求都是傳輸失敗，不送出
 * @param appCheckTokens 取得 App Check token 的能力
 * @param logWarning 記錄一則警告；內容不含 token 與回應的文字
 */
public class BackendServices(
    httpEngine: HttpClientEngine,
    host: String,
    appCheckTokens: AppCheckTokenSource,
    logWarning: (String) -> Unit,
) {

    /** 共用的用戶端 */
    private val client = BackendClient(httpEngine, BackendUrls.forHost(host), appCheckTokens, logWarning)

    /** 取得匯率表 */
    public val exchangeRates: ExchangeRateProvider = BackendExchangeRateProvider(client)

    /** 取得 AI 摘要的憑證與模型選單 */
    public val ai: BackendAiService = HttpBackendAiService(client)

    /**
     * 建立幣別清單的能力
     *
     * @param repository 保存快取的帳本資料
     * @param clock 目前的時間
     * @param reportFailure 記錄快取讀寫失敗的原因
     * @return 讀取與刷新幣別清單的能力
     */
    public fun makeCurrencyCatalog(
        repository: CurrencyMetadataRepository,
        clock: Clock,
        reportFailure: (PersistenceFailure) -> Unit,
    ): CurrencyCatalogProvider =
        BackendCurrencyCatalogProvider(client, LedgerCurrencyCodeCache(repository), clock, reportFailure)
}
