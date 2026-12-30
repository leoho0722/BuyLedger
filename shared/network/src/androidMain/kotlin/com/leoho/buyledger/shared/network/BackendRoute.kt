package com.leoho.buyledger.shared.network

import io.ktor.http.encodeURLPathPart

/** 後端的路由，內容見 `shared/backend-contract/README.md`「路由」；路徑、請求內容與使用的 token 都由這裡決定 */
internal sealed interface BackendRoute {

    /** 版本之後的路徑，開頭沒有斜線 */
    val path: String

    /** 請求內容的 JSON；`null` 時以 GET 送出，其他以 POST 送出 */
    val body: String?
        get() = null

    /** 第一次送出時使用的 token */
    val firstTokenKind: AppCheckTokenKind
        get() = AppCheckTokenKind.CACHED

    /** 回應 401 之後再送一次時使用的 token */
    val retryTokenKind: AppCheckTokenKind
        get() = AppCheckTokenKind.RENEWED

    /**
     * 匯率
     *
     * @property baseCurrencyCode 基準幣別代碼
     */
    data class ExchangeRates(val baseCurrencyCode: String) : BackendRoute {

        /** 基準幣別放在路徑裡 */
        override val path: String = "exchange-rates/${baseCurrencyCode.encodeURLPathPart()}"
    }

    /** 幣別清單 */
    data object Currencies : BackendRoute {

        /** 固定的路徑 */
        override val path: String = "currencies"
    }

    /** AI 模型選單 */
    data object AiModels : BackendRoute {

        /** 固定的路徑 */
        override val path: String = "ai-models"
    }

    /**
     * AI 憑證
     *
     * 看得到標頭的人可以拿 token 換取憑證，所以兩次都用有效時間較短的一種
     *
     * @property body 請求內容的 JSON
     */
    data class AiCredentials(override val body: String) : BackendRoute {

        /** 固定的路徑，供應商寫在請求內容 */
        override val path: String = "ai-credentials"

        /** 有效時間較短的 token */
        override val firstTokenKind: AppCheckTokenKind = AppCheckTokenKind.LIMITED_USE

        /** 每次要求都是新的，所以和第一次相同 */
        override val retryTokenKind: AppCheckTokenKind = AppCheckTokenKind.LIMITED_USE
    }
}
