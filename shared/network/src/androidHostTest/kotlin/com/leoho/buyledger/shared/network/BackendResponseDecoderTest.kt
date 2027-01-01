package com.leoho.buyledger.shared.network

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.jsonObject
import kotlin.test.Test
import kotlin.test.assertEquals

/** 以契約的樣本測試 [BackendResponseDecoder] */
class BackendResponseDecoderTest {

    /** 契約的樣本檔 */
    private val contract = ContractSamples()

    /** `exchange-rates.json` 的內容 */
    private val exchangeRates = ExchangeRatesResponse(
        base = "TWD",
        updatedAt = 1_766_534_401,
        source = "ExchangeRate-API",
        rates = mapOf(
            "BTC" to "0.000012",
            "JPY" to "4.7123",
            "KRW" to "44.0500",
            "TWD" to "1",
            "USD" to "0.03174",
        ),
    )

    /** `ai-credentials.json` 的內容 */
    private val accessToken = AICredentialsResponse(
        credentialType = "access_token",
        sealedKey = "AIJBbgVMaZvTB05H0p0MH7UoRadbMgNfoX1u1B/2LEjaudqG7w+T1Wj7h/LbWzU5ylEy0lESl9TsOsY5fiEt061nYFlpvbed" +
            "CSvz3fc=",
        expiresAfter = 3_540,
    )

    /** `ai-models.json` 的供應商 */
    private val modelProvider = AIModelProvider(
        id = "anthropic",
        defaultModel = "example-model-small",
        models = listOf(
            AIModel(id = "example-model-small", name = "Example Model Small"),
            AIModel(id = "example-model-large", name = "Example Model Large"),
        ),
    )

    /** `future/ai-models.json` 多出的供應商 */
    private val futureModelProvider = AIModelProvider(
        id = "future-provider",
        defaultModel = "future-model",
        models = listOf(
            AIModel(id = "future-model", name = "Future Model"),
        ),
    )

    /** 每個回應的樣本、讀取的方法與應有的結果 */
    private val samples = listOf(
        ResponseSample("exchange-rates.json", exchangeRates, BackendResponseDecoder::exchangeRates),
        ResponseSample(
            "exchange-rates-without-source.json",
            exchangeRates.copy(source = null),
            BackendResponseDecoder::exchangeRates,
        ),
        ResponseSample(
            "currencies.json",
            CurrenciesResponse(codes = listOf("AED", "JPY", "TWD", "USD")),
            BackendResponseDecoder::currencies,
        ),
        ResponseSample(
            "ai-models.json",
            AIModelsResponse(listOf(modelProvider)),
            BackendResponseDecoder::aiModels,
            futureExpected = AIModelsResponse(listOf(modelProvider, futureModelProvider)),
        ),
        ResponseSample("ai-credentials.json", accessToken, BackendResponseDecoder::aiCredentials),
        ResponseSample(
            "ai-credentials-api-key.json",
            accessToken.copy(credentialType = "api_key", expiresAfter = 86_400),
            BackendResponseDecoder::aiCredentials,
        ),
        ResponseSample(
            "ai-credentials-unknown-type.json",
            accessToken.copy(credentialType = "example_future_type"),
            BackendResponseDecoder::aiCredentials,
        ),
        ResponseSample("error.json", "rates_unavailable", BackendResponseDecoder::errorCode),
        ResponseSample("error-unknown-code.json", "example_future_code", BackendResponseDecoder::errorCode),
    )

    // spectra-scenario: backend-client-access / The backend adds fields and a provider
    // spectra-scenario: backend-client-access / The Android decoder rejects unknown fields
    // spectra-scenario: backend-client-access / The published contract changes
    /** 驗證每個回應的樣本和多了欄位的 `future/` 版都讀得懂，多出的供應商照樣交出；新增的樣本沒有列在這裡時失敗 */
    @Test
    fun decode_每個回應樣本與未來版_讀出應有的結果() {
        // When
        val decoded = samples.associate { sample ->
            sample.name to listOf(sample.name, "future/${sample.name}").map { sample.decode(contract.read(it)) }
        }

        // Then
        assertEquals(samples.associate { it.name to listOf(it.expected, it.futureExpected) }, decoded)
        assertEquals(contract.responseNames(), decoded.keys)
    }

    // spectra-scenario: backend-client-access / A rate keeps its exact value / rate text
    /** 驗證契約與規格列出的匯率寫法，可用的原樣保留，不可用的整份回應都讀不懂 */
    @Test
    fun exchangeRates_每種匯率寫法_原樣保留或讀不懂() {
        // Given
        val texts = Json.decodeFromString<RateTexts>(contract.read("rate-strings.json"))
        val valid = texts.valid + listOf("4.7123", "0.000012")
        val invalid = texts.invalid + listOf("4.7abc", "04.7", "+4.7", "1e-5", "0", "")

        // When
        val decoded = (valid + invalid).associateWith { text ->
            BackendResponseDecoder.exchangeRates(exchangeRatesBody(JsonPrimitive(text)))?.rates
        }

        // Then
        val expected = valid.associateWith { mapOf("JPY" to it) } + invalid.associateWith { null }
        assertEquals<Map<String, Map<String, String>?>>(expected, decoded)
    }

    /** 驗證缺少任何一個使用的欄位時讀不懂；選填的來源與沒有使用的欄位可以缺少 */
    @Test
    fun decode_各缺少一個欄位_只有來源與沒有使用的欄位可以缺少() {
        // When
        val readable = samples.flatMap { sample ->
            val fields = Json.parseToJsonElement(contract.read(sample.name)).jsonObject
            fields.keys
                .filter { sample.decode(JsonObject(fields - it).toString()) != null }
                .map { "${sample.name} $it" }
        }

        // Then
        val expected = listOf(
            "exchange-rates.json nextUpdateAt",
            "exchange-rates.json source",
            "exchange-rates-without-source.json nextUpdateAt",
            "currencies.json updatedAt",
            "ai-credentials.json provider",
            "ai-credentials-api-key.json provider",
            "ai-credentials-unknown-type.json provider",
        )
        assertEquals(expected, readable)
    }

    /** 驗證不是 JSON、API Gateway 自己的錯誤與型別不同的內容都讀不懂，也不丟出例外 */
    @Test
    fun decode_不是契約的格式_讀不懂() {
        // Given
        val bodies = listOf(
            "",
            "Too Many Requests",
            "null",
            "[]",
            """{"message":"Not Found"}""",
            """{"error":"rates_unavailable"}""",
            exchangeRatesBody(JsonPrimitive(4.7123)),
        )

        // When
        val readable = bodies.associateWith { body -> samples.mapNotNull { it.decode(body) } }

        // Then
        assertEquals(bodies.associateWith { emptyList<Any>() }, readable)
    }

    /**
     * 把樣本的匯率換成一個幣別
     *
     * @param rate JPY 的匯率
     * @return 匯率回應的內容
     */
    private fun exchangeRatesBody(rate: JsonElement): String {
        val fields = Json.parseToJsonElement(contract.read("exchange-rates.json")).jsonObject
        return JsonObject(fields + ("rates" to JsonObject(mapOf("JPY" to rate)))).toString()
    }

    /**
     * 一個回應的樣本
     *
     * @property name 樣本的檔名
     * @property expected 應有的結果
     * @property decode 讀取這種回應的方法
     * @property futureExpected `future/` 版應有的結果；只有清單內容會跟著多出來的回應和 [expected] 不同
     */
    private class ResponseSample(
        val name: String,
        val expected: Any,
        val decode: (String) -> Any?,
        val futureExpected: Any = expected,
    )

    /**
     * `rate-strings.json` 的內容
     *
     * @property valid 可以使用的匯率寫法
     * @property invalid 不可以使用的匯率寫法
     */
    @Serializable
    private class RateTexts(val valid: List<String>, val invalid: List<String>)
}
