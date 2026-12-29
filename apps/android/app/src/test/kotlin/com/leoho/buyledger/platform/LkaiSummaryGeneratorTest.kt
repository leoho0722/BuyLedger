@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.platform

import com.leoho.buyledger.shared.capabilities.AiCredential
import com.leoho.buyledger.shared.capabilities.AiCredentialType
import com.leoho.buyledger.shared.capabilities.AiSummaryEmitter
import com.leoho.buyledger.shared.capabilities.AiSummaryRequest
import com.leoho.buyledger.shared.capabilities.AiSummaryResult
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.capabilities.SecretText
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.MockEngineConfig
import io.ktor.client.engine.mock.MockRequestHandleScope
import io.ktor.client.engine.mock.respond
import io.ktor.client.engine.mock.toByteArray
import io.ktor.client.request.HttpRequestData
import io.ktor.client.request.HttpResponseData
import io.ktor.client.request.get
import io.ktor.http.HttpStatusCode
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.io.IOException
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試 AI 摘要的請求、串流與紀錄；供應商使用替身，內容是 Anthropic 的回應格式。失敗的分類由 [AiSummaryFailureCaseTableTest] 驗證 */
class LkaiSummaryGeneratorTest {

    /** 寫進 log 的內容 */
    private val warnings = mutableListOf<String>()

    /** 依序收到的文字片段 */
    private val chunks = mutableListOf<String>()

    /** 驗證指令與模型送往供應商，金鑰只在標頭 */
    @Test
    fun generate_摘要請求_指令與模型送往供應商() = runTest {
        // Given
        val engine = makeEngine { respond(completedStream("摘要")) }

        // When
        val result = generate(engine)

        // Then
        val request = engine.requestHistory.single()
        val body = Json.parseToJsonElement(request.body.toByteArray().decodeToString()).jsonObject
        val message = body
            .getValue("messages")
            .jsonArray
            .single()
            .jsonObject
        assertEquals(AiSummaryResult.Completed, result)
        assertEquals("https://api.anthropic.com/v1/messages", request.url.toString())
        assertEquals(listOf(API_KEY), request.headers.getAll("x-api-key"))
        assertEquals(null, request.headers["Authorization"])
        assertEquals("example-model", body.getValue("model").jsonPrimitive.content)
        assertEquals("16000", body.getValue("max_tokens").jsonPrimitive.content)
        assertEquals("user", message.getValue("role").jsonPrimitive.content)
        assertTrue(PROMPT in message.getValue("content").toString())
        assertFalse(API_KEY in body.toString())
    }

    // spectra-scenario: api-key-handling / A summary request carries the provider credential in a header
    // spectra-scenario: android-app / Streaming a summary
    /** 驗證短效 token 只放在 `Authorization` 標頭，不放進 API Key 的標頭與網址 */
    @Test
    fun generate_短效token_放在Authorization標頭() = runTest {
        // Given
        val engine = makeEngine { respond(completedStream("摘要")) }

        // When
        generate(engine, credentialType = AiCredentialType.ACCESS_TOKEN)

        // Then
        val request = engine.requestHistory.single()
        assertEquals(listOf("Bearer $API_KEY"), request.headers.getAll("Authorization"))
        assertEquals(null, request.headers["x-api-key"])
        assertEquals("https://api.anthropic.com/v1/messages", request.url.toString())
    }

    /** 驗證文字依序交出，空的片段略過 */
    @Test
    fun generate_多個片段_依序交出不含空的() = runTest {
        // When
        val result = generate(makeEngine { respond(completedStream("## 商品", "", "明細\n")) })

        // Then
        assertEquals(AiSummaryResult.Completed, result)
        assertEquals(listOf("## 商品", "明細\n"), chunks)
        assertEquals(emptyList(), warnings)
    }

    /** 驗證達到輸出上限時仍是完成，並記下原因 */
    @Test
    fun generate_達到輸出上限_完成並記下原因() = runTest {
        // When
        val result = generate(makeEngine { respond(completedStream("摘要", stopReason = "max_tokens")) })

        // Then
        assertEquals(AiSummaryResult.Completed, result)
        assertEquals(listOf("AI 摘要未完整結束：MAX_OUTPUT_TOKENS"), warnings)
    }

    /** 驗證連線中斷是傳輸失敗 */
    @Test
    fun generate_連線中斷_傳輸失敗() = runTest {
        // When
        val result = generate(makeEngine { throw IOException("$SERVICE_TEXT https://api.anthropic.com") })

        // Then
        assertEquals(AiSummaryResult.Failed(NetworkFailure.Transport), result)
        assertEquals(
            listOf("AI 摘要串流失敗：Couldn't connect to the service. Check your network connection."),
            warnings,
        )
    }

    /** 驗證供應商的說明、拒答的原因、網址與金鑰都不在 log 與結果裡 */
    @Test
    fun generate_失敗帶有說明_log與結果都沒有() = runTest {
        // Given
        val handlers = listOf<suspend MockRequestHandleScope.() -> HttpResponseData>(
            { respond(errorBody("invalid_request_error"), HttpStatusCode.BadRequest) },
            { respond(event("error", errorBody("future_error"))) },
            { respond(event("message_delta", REFUSAL) + event("message_stop", MESSAGE_STOP)) },
            { throw IOException("$SERVICE_TEXT https://api.anthropic.com") },
        )

        // When
        val results = handlers.map { handler -> generate(makeEngine { handler() }) }

        // Then
        val failures = listOf(
            NetworkFailure.Api("invalid_request"),
            NetworkFailure.Decoding,
            NetworkFailure.Api("refused"),
            NetworkFailure.Transport,
        )
        assertEquals(failures.map { AiSummaryResult.Failed(it) }, results)
        assertEquals(handlers.size, warnings.size)
        val written = (warnings + results.map { it.toString() }).joinToString("\n")
        for (secret in listOf(SERVICE_TEXT, API_KEY, PROMPT, "anthropic.com")) {
            assertFalse(secret in written, written)
        }
    }

    /** 驗證認不得的供應商不送出請求 */
    @Test
    fun generate_認不得的供應商_不送出請求() = runTest {
        // Given
        val engine = makeEngine { respond("") }

        // When
        val result = generate(engine, providerId = "future-provider")

        // Then
        assertEquals(AiSummaryResult.Failed(NetworkFailure.Unclassified), result)
        assertEquals(emptyList(), engine.requestHistory)
        assertEquals(listOf("AI 摘要無法啟動：認不得的供應商 future-provider"), warnings)
    }

    /** 驗證取消時請求跟著中止，不回報結果也不記錄 */
    @Test
    fun generate_取消_請求跟著中止() = runTest {
        // Given
        val isCancelled = CompletableDeferred<Boolean>()
        val engine = makeEngine {
            try {
                awaitCancellation()
            } finally {
                isCancelled.complete(true)
            }
        }
        var result: AiSummaryResult? = null
        val job = launch { result = generate(engine) }
        runCurrent()

        // When
        job.cancel()
        runCurrent()

        // Then
        assertTrue(isCancelled.await())
        assertEquals(null, result)
        assertEquals(emptyList(), warnings)
    }

    /** 驗證摘要結束後不關閉 engine：同一個 engine 仍可以產生下一次摘要，也能給後端的用戶端使用 */
    @Test
    fun generate_連續兩次_同一個engine仍可以使用() = runTest {
        // Given
        val engine = makeEngine { respond(completedStream("摘要")) }

        // When
        val results = List(2) { generate(engine) }
        val response = HttpClient(engine).use { it.get("https://api.example.com/v1/currencies") }

        // Then
        assertEquals(List(2) { AiSummaryResult.Completed }, results)
        assertEquals(HttpStatusCode.OK, response.status)
    }

    /**
     * 產生一次摘要
     *
     * @param engine 供應商的替身
     * @param providerId 供應商代碼
     * @param credentialType 憑證的種類
     * @return 整體結果
     */
    private suspend fun generate(
        engine: MockEngine,
        providerId: String = "anthropic",
        credentialType: AiCredentialType = AiCredentialType.API_KEY,
    ): AiSummaryResult {
        val emitter = object : AiSummaryEmitter {
            override fun emit(chunk: String) {
                chunks += chunk
            }
        }
        val request = AiSummaryRequest(
            prompt = PROMPT,
            providerId = providerId,
            model = "example-model",
            credential = AiCredential(credentialType, SecretText(API_KEY)),
        )
        return LkaiSummaryGenerator(engine, warnings::add).generate(request, emitter)
    }

    /**
     * 建立供應商的替身，在測試的虛擬時間執行
     *
     * @receiver 提供派送器的測試
     * @param handler 對請求的回應
     * @return 記下請求的 engine
     */
    private fun TestScope.makeEngine(
        handler: suspend MockRequestHandleScope.(HttpRequestData) -> HttpResponseData,
    ): MockEngine = MockEngine(
        MockEngineConfig().apply {
            dispatcher = StandardTestDispatcher(testScheduler)
            addHandler(handler)
        },
    )
}

/** 測試使用的憑證，不是真的 */
private const val API_KEY = "example-key-not-real"

/** 測試使用的指令 */
private const val PROMPT = "請總結這批訂單"

/** 供應商的說明，可能引用使用者的內容 */
private const val SERVICE_TEXT = "service-quoted-text"

/** 帶有拒答原因的事件；LKAIKit 只讀 `category` */
private const val REFUSAL =
    """{"type":"message_delta","delta":{"stop_reason":"refusal","stop_details":{"category":"$SERVICE_TEXT"}}}"""

/** 串流正常結束的事件 */
private const val MESSAGE_STOP = """{"type":"message_stop"}"""

/**
 * 一個 server-sent event
 *
 * @param name 事件的名稱
 * @param data 事件的 JSON
 * @return 事件的文字
 */
private fun event(name: String, data: String): String = "event: $name\ndata: $data\n\n"

/**
 * 一段文字的事件
 *
 * @param text 文字片段
 * @return 事件的文字
 */
private fun textDelta(text: String): String = event(
    "content_block_delta",
    """{"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":${JsonPrimitive(text)}}}""",
)

/**
 * 有結束事件的串流
 *
 * @param texts 依序的文字片段
 * @param stopReason 結束的原因
 * @return 回應內容
 */
private fun completedStream(vararg texts: String, stopReason: String = "end_turn"): String =
    texts.joinToString("") { textDelta(it) } +
        event("message_delta", """{"type":"message_delta","delta":{"stop_reason":"$stopReason"}}""") +
        event("message_stop", MESSAGE_STOP)

/**
 * 供應商的錯誤內容
 *
 * @param type 錯誤的類型
 * @return JSON 文字
 */
private fun errorBody(type: String): String = """{"type":"error","error":{"type":"$type","message":"$SERVICE_TEXT"}}"""
