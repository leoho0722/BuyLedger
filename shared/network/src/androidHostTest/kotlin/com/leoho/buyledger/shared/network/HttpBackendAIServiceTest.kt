package com.leoho.buyledger.shared.network

import com.leoho.buyledger.shared.capabilities.AICredentialIssueResult
import com.leoho.buyledger.shared.capabilities.AIMenuModel
import com.leoho.buyledger.shared.capabilities.AIMenuProvider
import com.leoho.buyledger.shared.capabilities.AIModelMenuResult
import com.leoho.buyledger.shared.capabilities.IssuedAICredential
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.capabilities.SecretText
import io.ktor.http.HttpMethod
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNotEquals

/** 以契約的樣本測試 [HttpBackendAIService]；回應的分類見 `backend-ai-service-cases.json`，重試與時限由 [BackendClientTest] 涵蓋 */
class HttpBackendAIServiceTest {

    /** 契約的樣本檔 */
    private val contract = ContractSamples()

    /** 和後端共用的金鑰對與憑證明文 */
    private val sealedSample = SealedCredentialSample.load(contract)

    /** 樣本的 `access_token` 憑證 */
    private val accessToken = IssuedAICredential(
        type = "access_token",
        secret = SecretText(sealedSample.plaintext),
        expiresAfterSeconds = 3_540,
    )

    /** 驗證三種憑證和它們的 `future/` 版都解出內容，並原樣交出種類與有效的秒數 */
    @Test
    fun issueCredential_每份憑證樣本_交出種類內容與有效的秒數() = runTest {
        // Given
        val expected = mapOf(
            "ai-credentials.json" to accessToken,
            "ai-credentials-api-key.json" to accessToken.copy(type = "api_key", expiresAfterSeconds = 86_400),
            "ai-credentials-unknown-type.json" to accessToken.copy(type = "example_future_type"),
        )

        // When
        val issued = expected.mapValues { (name, _) ->
            listOf(name, "future/$name").map { issue(contract.read(it)) }
        }

        // Then
        assertEquals(
            expected.mapValues { (_, credential) -> List(2) { AICredentialIssueResult.Issued(credential) } },
            issued,
        )
    }

    // spectra-scenario: api-key-handling / Opening the shared sample
    /** 驗證請求和契約的樣本相同，而且以有效時間較短的 token 送出 */
    @Test
    fun issueCredential_樣本的金鑰對_請求和契約的樣本相同() = runTest {
        // Given
        val engine = makeBackendEngine(contract.read("ai-credentials.json"))
        val tokens = FakeAppCheckTokens()

        // When
        makeService(makeBackendClient(engine, tokens)).issueCredential("anthropic")

        // Then
        val request = engine.requestHistory.single()
        assertEquals(HttpMethod.Post, request.method)
        assertEquals("https://$TEST_HOST/v1/ai-credentials", request.url.toString())
        assertEquals(
            Json.parseToJsonElement(contract.read("ai-credentials-request.json")),
            Json.parseToJsonElement(request.bodyText()),
        )
        assertEquals(listOf(AppCheckTokenKind.LIMITED_USE), tokens.requests)
    }

    /** 驗證連續兩次取得憑證送出不同的公鑰 */
    @Test
    fun issueCredential_連續兩次_公鑰不同() = runTest {
        // Given
        val engine = makeBackendEngine(contract.read("ai-credentials.json"))
        val tokens = FakeAppCheckTokens(FakeAppCheckTokens.issued("first"), FakeAppCheckTokens.issued("second"))
        val service = HttpBackendAIService(makeBackendClient(engine, tokens))

        // When
        repeat(2) { service.issueCredential("anthropic") }

        // Then
        val (first, second) = engine.requestHistory.map {
            Json
                .parseToJsonElement(it.bodyText())
                .jsonObject
                .getValue("publicKey")
                .jsonPrimitive.content
        }
        assertNotEquals(first, second)
    }

    /** 驗證以另一把公鑰密封的憑證解不開，是回應的內容讀不懂 */
    @Test
    fun issueCredential_以另一把公鑰密封_是回應讀不懂() = runTest {
        // Given
        val engine = makeBackendEngine(contract.read("ai-credentials.json"))

        // When
        val result = HttpBackendAIService(makeBackendClient(engine)).issueCredential("anthropic")

        // Then
        assertEquals(AICredentialIssueResult.Failed(NetworkFailure.Decoding), result)
    }

    /** 驗證結果轉成文字時看不到憑證 */
    @Test
    fun issueCredential_轉成文字_沒有憑證的內容() = runTest {
        // When
        val result = issue(contract.read("ai-credentials.json"))

        // Then
        val credential = assertIs<AICredentialIssueResult.Issued>(result).credential
        assertEquals(sealedSample.plaintext, credential.secret.reveal())
        assertFalse(sealedSample.plaintext in result.toString())
    }

    // spectra-scenario: backend-client-access / The backend adds fields and a provider
    /** 驗證模型選單和它的 `future/` 版，這個版本支援的供應商內容相同 */
    @Test
    fun fetchModelMenu_樣本與未來版_支援的供應商相同() = runTest {
        // When
        val menus = listOf("ai-models.json", "future/ai-models.json").map { name ->
            val client = makeBackendClient(makeBackendEngine(contract.read(name)))
            assertIs<AIModelMenuResult.Success>(makeService(client).fetchModelMenu())
        }

        // Then
        val provider = AIMenuProvider(
            id = "anthropic",
            defaultModel = "example-model-small",
            models = listOf(
                AIMenuModel(id = "example-model-small", name = "Example Model Small"),
                AIMenuModel(id = "example-model-large", name = "Example Model Large"),
            ),
        )
        val providerIds = menus.map { menu -> menu.providers.map { it.id } }
        assertEquals(listOf(listOf("anthropic"), listOf("anthropic", "future-provider")), providerIds)
        assertEquals(List(2) { listOf(provider) }, menus.map { menu -> menu.providers.filter { it.id == "anthropic" } })
    }

    /**
     * 建立使用樣本金鑰對的服務
     *
     * @param client 呼叫後端的用戶端
     * @return 解得開憑證樣本的服務
     */
    private fun makeService(client: BackendClient): HttpBackendAIService =
        HttpBackendAIService(client, sealedSample::keyPair)

    /**
     * 以固定的回應取得一次憑證
     *
     * @param body 回應內容
     * @return 取得憑證的結果
     */
    private suspend fun issue(body: String): AICredentialIssueResult =
        makeService(makeBackendClient(makeBackendEngine(body))).issueCredential("anthropic")
}
