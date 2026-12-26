package com.leoho.buyledger.shared.capabilities

/**
 * 依請求的次序決定回應的 [BackendAiService]
 *
 * @property issue 產生憑證的回應，參數是第幾次請求 (從 1 開始)
 */
internal class FakeBackendAiService(
    private val issue: suspend (Int) -> AiCredentialIssueResult,
) : BackendAiService {

    /** 依序收到的憑證請求的供應商代碼 */
    val requestedProviderIds = mutableListOf<String>()

    /**
     * 記下請求並回傳 [issue] 的結果
     *
     * @param providerId 供應商代碼
     * @return [issue] 的結果
     */
    override suspend fun issueCredential(providerId: String): AiCredentialIssueResult {
        requestedProviderIds += providerId
        return issue(requestedProviderIds.size)
    }

    /**
     * 測試沒有使用模型選單
     *
     * @return 不會返回
     * @throws IllegalStateException 被呼叫時
     */
    override suspend fun fetchModelMenu(): AiModelMenuResult = error("測試沒有準備模型選單")
}
