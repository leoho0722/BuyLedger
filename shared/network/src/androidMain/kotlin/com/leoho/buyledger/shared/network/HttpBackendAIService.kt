package com.leoho.buyledger.shared.network

import com.leoho.buyledger.shared.capabilities.AICredentialIssueResult
import com.leoho.buyledger.shared.capabilities.AIMenuModel
import com.leoho.buyledger.shared.capabilities.AIMenuProvider
import com.leoho.buyledger.shared.capabilities.AIModelMenuResult
import com.leoho.buyledger.shared.capabilities.BackendAIService
import com.leoho.buyledger.shared.capabilities.IssuedAICredential
import com.leoho.buyledger.shared.capabilities.NetworkFailure

/** 供應商不在後端的模型選單內時的錯誤代碼 */
private const val UNSUPPORTED_PROVIDER = "unsupported_provider"

/**
 * 以後端的 HTTP 路由取得 AI 摘要的憑證與模型選單
 *
 * @property client 呼叫後端的用戶端
 * @property makeKeyPair 產生這一次請求的金鑰對
 */
internal class HttpBackendAIService(
    private val client: BackendClient,
    private val makeKeyPair: () -> AICredentialKeyPair = AICredentialKeyPair::generate,
) : BackendAIService {

    /**
     * 取得一個供應商的憑證，每次都使用新的金鑰對
     *
     * @param providerId 供應商代碼
     * @return 憑證或失敗的原因；解不開時視為回應的內容讀不懂
     */
    override suspend fun issueCredential(providerId: String): AICredentialIssueResult {
        val keyPair = makeKeyPair()
        val request = AICredentialsRequest(provider = providerId, publicKey = keyPair.publicKey)
        return when (val answer = client.fetchResponse(BackendRoute.AICredentials(request.toJson()))) {
            is BackendResult.Failed -> AICredentialIssueResult.Failed(answer.failure)
            is BackendResult.Success -> issueResult(answer.value, keyPair, providerId)
        }
    }

    /**
     * 取得可以選擇的模型
     *
     * @return 回應中的全部供應商，包含這個版本不支援的，或失敗的類別
     */
    override suspend fun fetchModelMenu(): AIModelMenuResult =
        when (val result = client.load(BackendRoute.AIModels, BackendResponseDecoder::aiModels)) {
            is BackendResult.Failed -> AIModelMenuResult.Failed(result.failure)
            is BackendResult.Success -> AIModelMenuResult.Success(result.value.providers.map(::menuProvider))
        }

    /**
     * 由回應解出憑證
     *
     * @param response 任何狀態碼的回應
     * @param keyPair 這一次請求的金鑰對
     * @param providerId 請求的供應商代碼
     * @return 憑證或失敗的原因
     */
    private fun issueResult(
        response: BackendResponse,
        keyPair: AICredentialKeyPair,
        providerId: String,
    ): AICredentialIssueResult {
        // 先看狀態碼：其他狀態碼帶著同一個代碼時仍是失敗，可以重試
        if (response.statusCode == 400 && response.errorCode == UNSUPPORTED_PROVIDER) {
            return AICredentialIssueResult.NotOffered
        }
        return when (val content = response.read(BackendResponseDecoder::aiCredentials)) {
            is BackendResult.Failed -> AICredentialIssueResult.Failed(content.failure)

            is BackendResult.Success ->
                keyPair
                    .open(content.value.sealedKey, providerId)
                    ?.let { secret ->
                        val credential = IssuedAICredential(
                            type = content.value.credentialType,
                            secret = secret,
                            expiresAfterSeconds = content.value.expiresAfter,
                        )
                        AICredentialIssueResult.Issued(credential)
                    }
                    ?: AICredentialIssueResult.Failed(NetworkFailure.Decoding)
        }
    }

    /**
     * 轉成共用程式碼使用的型別
     *
     * @param provider 回應的供應商
     * @return 模型選單的供應商
     */
    private fun menuProvider(provider: AIModelProvider): AIMenuProvider = AIMenuProvider(
        id = provider.id,
        defaultModel = provider.defaultModel,
        models = provider.models.map { AIMenuModel(id = it.id, name = it.name) },
    )
}
