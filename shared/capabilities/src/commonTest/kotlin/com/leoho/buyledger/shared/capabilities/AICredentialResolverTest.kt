package com.leoho.buyledger.shared.capabilities

import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試 [AICredentialResolver] 決定使用哪一個憑證 */
class AICredentialResolverTest {

    /** 使用者自己的假金鑰 */
    private val ownKey = SecretText("example-own-key")

    // spectra-scenario: api-key-handling / A saved key is used for the summary
    /** 驗證存過自己的金鑰時直接使用，以供應商的帳號名稱讀取，不向後端取得憑證 */
    @Test
    fun resolve_存過自己的金鑰_直接使用而且不詢問後端() = runTest {
        // Given
        val accounts = mutableListOf<String>()
        val service = MockBackendAIService { makeIssued("example-token-$it") }
        val resolver = makeResolver(service) { account ->
            accounts += account
            CredentialReadResult.Found(ownKey)
        }

        // When
        val result = resolver.resolve("anthropic")

        // Then
        assertEquals(makeOwn(), result)
        assertEquals(listOf(AISummaryProviderOption.ANTHROPIC.credentialAccount), accounts)
        assertEquals(emptyList(), service.requestedProviderIds)
    }

    // spectra-scenario: api-key-handling / Clearing the saved key returns to the issued credential
    /** 驗證每次都重新讀取自己的金鑰，清除後改用發放的憑證，記憶體內原本的那一個還能使用 */
    @Test
    fun resolve_清除自己的金鑰_沿用記憶體內發放的憑證() = runTest {
        // Given
        var saved: CredentialReadResult = CredentialReadResult.Missing
        val service = MockBackendAIService { makeIssued("example-token-$it") }
        val resolver = makeResolver(service) { saved }

        // When
        val before = resolver.resolve("anthropic")
        saved = CredentialReadResult.Found(ownKey)
        val whileSaved = resolver.resolve("anthropic")
        saved = CredentialReadResult.Missing
        val afterClearing = resolver.resolve("anthropic")

        // Then
        val issued = makeAvailable("example-token-1")
        assertEquals(listOf(issued, makeOwn(), issued), listOf(before, whileSaved, afterClearing))
        assertEquals(1, service.requestedProviderIds.size)
    }

    // spectra-scenario: api-key-handling / The saved key cannot be read
    /** 驗證讀不出自己的金鑰時使用發放的憑證，平台回報失敗與丟出錯誤都一樣 */
    @Test
    fun resolve_讀不出自己的金鑰_使用發放的憑證() = runTest {
        // Given
        val reads = listOf<(String) -> CredentialReadResult>(
            { CredentialReadResult.Failed(CredentialStorageFailure.UNAVAILABLE) },
            { CredentialReadResult.Failed(CredentialStorageFailure.FAILED) },
            { error("platform") },
        )

        for (read in reads) {
            val resolver = makeResolver(MockBackendAIService { makeIssued("example-token-$it") }, read)

            // When
            val result = resolver.resolve("anthropic")

            // Then
            assertEquals(makeAvailable("example-token-1"), result)
        }
    }

    /** 驗證只取得自己的金鑰時，不論有沒有存過都不詢問後端 */
    @Test
    fun resolveOwn_有或沒有自己的金鑰_不詢問後端() = runTest {
        // Given
        val service = MockBackendAIService { makeIssued("example-token-$it") }
        val saved = makeResolver(service) { CredentialReadResult.Found(ownKey) }
        val missing = makeResolver(service)

        // When
        val results = listOf(saved.resolveOwn("anthropic"), missing.resolveOwn("anthropic"), saved.resolveOwn("openai"))

        // Then
        assertEquals(listOf(makeOwn(), AICredentialResult.NotOffered, AICredentialResult.NotOffered), results)
        assertEquals(emptyList(), service.requestedProviderIds)
    }

    /** 驗證使用後端發放的憑證，並標明來源與種類 */
    @Test
    fun resolve_後端發放憑證_回傳憑證與來源() = runTest {
        // Given
        val service = MockBackendAIService { makeIssued("example-token-$it") }
        val resolver = makeResolver(service)

        // When
        val result = resolver.resolve("anthropic")

        // Then
        assertEquals(makeAvailable("example-token-1"), result)
        assertEquals(listOf("anthropic"), service.requestedProviderIds)
    }

    /** 驗證後端回報的失敗原樣交出 */
    @Test
    fun resolve_取得失敗_回傳失敗的類別() = runTest {
        // Given
        val service = MockBackendAIService { AICredentialIssueResult.Failed(NetworkFailure.Http(503)) }
        val resolver = makeResolver(service)

        // When
        val result = resolver.resolve("anthropic")

        // Then
        assertEquals(AICredentialResult.Failed(NetworkFailure.Http(503)), result)
    }

    /** 驗證目錄沒有的供應商不向後端取得憑證 */
    @Test
    fun resolve_供應商不存在_不詢問後端() = runTest {
        // Given
        val service = MockBackendAIService { makeIssued("example-token-$it") }
        val resolver = makeResolver(service)

        // When
        val result = resolver.resolve("openai")

        // Then
        assertEquals(AICredentialResult.NotOffered, result)
        assertEquals(emptyList(), service.requestedProviderIds)
    }

    /** 驗證換新時拿到不同的憑證，捨棄之後下一次重新取得 */
    @Test
    fun replaceIssued與discardIssued_依序呼叫_每次都不再使用被拒絕的憑證() = runTest {
        // Given
        val service = MockBackendAIService { makeIssued("example-token-$it") }
        val resolver = makeResolver(service)
        resolver.resolve("anthropic")

        // When
        val replacement = resolver.replaceIssued("anthropic", makeCredential("example-token-1"))
        resolver.discardIssued("anthropic", makeCredential("example-token-2"))
        val next = resolver.resolve("anthropic")

        // Then
        assertEquals(makeAvailable("example-token-2"), replacement)
        assertEquals(makeAvailable("example-token-3"), next)
    }

    /**
     * 建立受測的物件
     *
     * @param service 後端的替身
     * @param readOwnKey 讀取使用者自己的金鑰的結果，參數是帳號名稱；預設沒有存過
     * @return 記憶體內沒有憑證的 [AICredentialResolver]
     */
    private fun TestScope.makeResolver(
        service: BackendAIService,
        readOwnKey: (String) -> CredentialReadResult = { CredentialReadResult.Missing },
    ): AICredentialResolver = AICredentialResolver(
        ownKeys = StubSecureCredentialStorage(onRead = readOwnKey),
        issued = IssuedAICredentialSource(service, backgroundScope, VirtualClock(this)),
    )

    /**
     * 建立使用自己的金鑰的結果
     *
     * @return 內容是 [ownKey]，種類是 API Key
     */
    private fun makeOwn(): AICredentialResult =
        AICredentialResult.Available(AICredential(AICredentialType.API_KEY, ownKey), AICredentialOrigin.OWN)

    /**
     * 建立後端發放憑證的回應
     *
     * @param secret 憑證的內容
     * @return 一小時內可以使用的回應
     */
    private fun makeIssued(secret: String): AICredentialIssueResult =
        AICredentialIssueResult.Issued(IssuedAICredential("access_token", SecretText(secret), 3_540))

    /**
     * 建立憑證
     *
     * @param secret 憑證的內容
     * @return 憑證
     */
    private fun makeCredential(secret: String): AICredential =
        AICredential(AICredentialType.ACCESS_TOKEN, SecretText(secret))

    /**
     * 建立有憑證可用的結果
     *
     * @param secret 憑證的內容
     * @return 來源是後端的結果
     */
    private fun makeAvailable(secret: String): AICredentialResult =
        AICredentialResult.Available(makeCredential(secret), AICredentialOrigin.ISSUED)
}
