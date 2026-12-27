package com.leoho.buyledger.shared.capabilities

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest

/** 測試 [AiCredentialResolver] 決定使用哪一個憑證 */
class AiCredentialResolverTest {

    /** 驗證使用後端發放的憑證，並標明來源與種類 */
    @Test
    fun resolve_後端發放憑證_回傳憑證與來源() = runTest {
        // Given
        val service = FakeBackendAiService { makeIssued("example-token-$it") }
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
        val service = FakeBackendAiService { AiCredentialIssueResult.Failed(NetworkFailure.Http(503)) }
        val resolver = makeResolver(service)

        // When
        val result = resolver.resolve("anthropic")

        // Then
        assertEquals(AiCredentialResult.Failed(NetworkFailure.Http(503)), result)
    }

    /** 驗證目錄沒有的供應商不向後端取得憑證 */
    @Test
    fun resolve_供應商不存在_不詢問後端() = runTest {
        // Given
        val service = FakeBackendAiService { makeIssued("example-token-$it") }
        val resolver = makeResolver(service)

        // When
        val result = resolver.resolve("openai")

        // Then
        assertEquals(AiCredentialResult.NotOffered, result)
        assertEquals(emptyList(), service.requestedProviderIds)
    }

    /** 驗證換新時拿到不同的憑證，捨棄之後下一次重新取得 */
    @Test
    fun replaceIssued與discardIssued_依序呼叫_每次都不再使用被拒絕的憑證() = runTest {
        // Given
        val service = FakeBackendAiService { makeIssued("example-token-$it") }
        val resolver = makeResolver(service)
        resolver.resolve("anthropic")

        // When
        val replacement = resolver.replaceIssued("anthropic", makeCredential("example-token-1"))
        resolver.discardIssued("anthropic", makeCredential("example-token-2"))
        val next = resolver.resolve("anthropic")

        // Then
        assertEquals(listOf(makeAvailable("example-token-2"), makeAvailable("example-token-3")), listOf(replacement, next))
    }

    /**
     * 建立受測的物件
     *
     * @param service 後端的替身
     * @return 記憶體內沒有憑證的 [AiCredentialResolver]
     */
    private fun TestScope.makeResolver(service: BackendAiService): AiCredentialResolver =
        AiCredentialResolver(IssuedAiCredentialSource(service, backgroundScope, VirtualClock(this)))

    /**
     * 建立後端發放憑證的回應
     *
     * @param secret 憑證的內容
     * @return 一小時內可以使用的回應
     */
    private fun makeIssued(secret: String): AiCredentialIssueResult =
        AiCredentialIssueResult.Issued(IssuedAiCredential("access_token", SecretText(secret), 3_540))

    /**
     * 建立憑證
     *
     * @param secret 憑證的內容
     * @return 憑證
     */
    private fun makeCredential(secret: String): AiCredential =
        AiCredential(AiCredentialType.ACCESS_TOKEN, SecretText(secret))

    /**
     * 建立有憑證可用的結果
     *
     * @param secret 憑證的內容
     * @return 來源是後端的結果
     */
    private fun makeAvailable(secret: String): AiCredentialResult =
        AiCredentialResult.Available(makeCredential(secret), AiCredentialOrigin.ISSUED)
}
