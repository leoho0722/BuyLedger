package com.leoho.buyledger.shared.capabilities

/**
 * 依請求的次序決定回應的 [BackendAIService]；沒有指定的回應被要求時丟出錯誤
 *
 * @property menu 產生選單的回應，參數是第幾次請求 (從 1 開始)
 * @property issue 產生憑證的回應，參數是第幾次請求 (從 1 開始)
 */
internal class MockBackendAIService(
    private val menu: suspend (Int) -> AIModelMenuResult = { error("測試沒有準備模型選單") },
    private val issue: suspend (Int) -> AICredentialIssueResult = { error("測試沒有準備憑證") },
) : BackendAIService {

    /** 依序收到的憑證請求的供應商代碼 */
    val requestedProviderIds = mutableListOf<String>()

    /** 收到的選單請求次數 */
    var menuRequestCount = 0
        private set

    /**
     * 記下請求並回傳 [issue] 的結果
     *
     * @param providerId 供應商代碼
     * @return [issue] 的結果
     */
    override suspend fun issueCredential(providerId: String): AICredentialIssueResult {
        requestedProviderIds += providerId
        return issue(requestedProviderIds.size)
    }

    /**
     * 記下請求並回傳 [menu] 的結果
     *
     * @return [menu] 的結果
     */
    override suspend fun fetchModelMenu(): AIModelMenuResult {
        menuRequestCount += 1
        return menu(menuRequestCount)
    }
}
