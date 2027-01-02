package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.network.AppCheckTokenSource
import com.leoho.buyledger.shared.network.BackendServices
import io.ktor.client.engine.HttpClientEngine

/**
 * 由 BuyLedger 後端提供的網路能力；後端的用戶端只在這裡建立，App 只交出平台自己的部分
 *
 * @param httpEngine 送出請求的 engine，由 App 擁有；不可以跟隨轉址，也不可以記錄標頭
 * @param host 建置設定的後端主機名稱；空的或不能使用時，每個請求都是傳輸失敗，不送出
 * @param appCheckTokens 取得 App Check token 的能力
 * @param logWarning 記錄一則警告；內容不含 token 與回應的文字
 * @return 匯率、幣別清單與 AI 憑證的能力
 */
public fun makeBackendNetworkBindings(
    httpEngine: HttpClientEngine,
    host: String,
    appCheckTokens: AppCheckTokenSource,
    logWarning: (String) -> Unit,
): AndroidNetworkBindings {
    val services = BackendServices(httpEngine, host, appCheckTokens, logWarning)
    return AndroidNetworkBindings(
        exchangeRates = services.exchangeRates,
        makeCurrencyCatalog = { repository, clock ->
            services.makeCurrencyCatalog(repository, clock) { failure ->
                logWarning("幣別清單的快取讀寫失敗：${failure.logText}")
            }
        },
        backendAI = services.ai,
    )
}

/** 寫進 log 的失敗原因；原本的例外只寫類別，它的訊息可能包含 SQL 與檔案的路徑 */
internal val PersistenceFailure.logText: String
    get() = when (this) {
        is PersistenceFailure.FetchFailed -> "FetchFailed：${cause.javaClass.simpleName}"

        is PersistenceFailure.SaveFailed -> "SaveFailed：${cause.javaClass.simpleName}"

        PersistenceFailure.DatabaseUnavailable,
        is PersistenceFailure.DataCorruption,
        is PersistenceFailure.UnstorableValue,
        is PersistenceFailure.PhotoCorruption,
        is PersistenceFailure.PhotoContentMismatch,
        -> toString()
    }
