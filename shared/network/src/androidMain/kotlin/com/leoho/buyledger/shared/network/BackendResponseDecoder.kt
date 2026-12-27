package com.leoho.buyledger.shared.network

import kotlinx.serialization.DeserializationStrategy
import kotlinx.serialization.json.Json

/**
 * 讀取後端的回應，格式見 `shared/backend-contract/README.md`
 *
 * 內容讀不懂時一律回傳 `null`，不丟出例外：kotlinx.serialization 的錯誤訊息會引用回應的內容
 */
internal object BackendResponseDecoder {

    /** 忽略不認得的欄位；沒有這個設定時，後端多加一個欄位，已安裝的 App 就讀不懂回應 */
    private val json = Json { ignoreUnknownKeys = true }

    /**
     * 讀取匯率
     *
     * @param body 回應的內容
     * @return 匯率；任何一個匯率的寫法不符合契約時也是 `null`
     */
    fun exchangeRates(body: String): ExchangeRatesResponse? = decode(ExchangeRatesResponse.serializer(), body)

    /**
     * 讀取幣別清單
     *
     * @param body 回應的內容
     * @return 幣別清單；讀不懂時為 `null`
     */
    fun currencies(body: String): CurrenciesResponse? = decode(CurrenciesResponse.serializer(), body)

    /**
     * 讀取 AI 模型選單
     *
     * @param body 回應的內容
     * @return 模型選單，包含這個版本不支援的供應商；讀不懂時為 `null`
     */
    fun aiModels(body: String): AiModelsResponse? = decode(AiModelsResponse.serializer(), body)

    /**
     * 讀取 AI 憑證；內容還是密封的
     *
     * @param body 回應的內容
     * @return AI 憑證；讀不懂時為 `null`
     */
    fun aiCredentials(body: String): AiCredentialsResponse? = decode(AiCredentialsResponse.serializer(), body)

    /**
     * 讀取錯誤代碼；先看狀態碼，不是 2xx 時才讀
     *
     * @param body 回應的內容
     * @return 錯誤代碼，可能是這個版本不認得的；內容不是後端的錯誤格式時為 `null`，例如 API Gateway 自己產生的錯誤
     */
    fun errorCode(body: String): String? = decode(ErrorResponse.serializer(), body)?.error?.code

    /**
     * 把 JSON 讀成指定的型別
     *
     * @param T 回應的型別
     * @param deserializer [T] 的解碼方式
     * @param body 回應的內容
     * @return 讀出的值；讀不懂時為 `null`
     */
    private fun <T> decode(deserializer: DeserializationStrategy<T>, body: String): T? = try {
        json.decodeFromString(deserializer, body)
    } catch (_: IllegalArgumentException) {
        // 格式錯誤的 `SerializationException` 是它的子類別
        null
    }
}
