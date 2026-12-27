package com.leoho.buyledger.shared.capabilities

import kotlin.coroutines.cancellation.CancellationException

/**
 * 決定 AI 摘要要用哪一個憑證
 *
 * @property issued 後端發放的憑證
 */
public class AiCredentialResolver(private val issued: IssuedAiCredentialSource) {

    /**
     * 取得一個供應商的憑證
     *
     * @param providerId 供應商代碼
     * @return 憑證或失敗的類別；目錄沒有這個供應商時是 [AiCredentialResult.NotOffered]
     * @throws CancellationException 呼叫端被取消時
     */
    public suspend fun resolve(providerId: String): AiCredentialResult =
        if (AiSummaryProviderOption.find(providerId) == null) {
            AiCredentialResult.NotOffered
        } else {
            issued.obtain(providerId)
        }

    /**
     * 供應商拒絕後端發放的憑證之後換一個新的，規則見 [IssuedAiCredentialSource.replace]
     *
     * @param providerId 供應商代碼
     * @param rejected 被拒絕的憑證
     * @return 新的憑證或失敗的類別
     * @throws CancellationException 呼叫端被取消時
     */
    public suspend fun replaceIssued(providerId: String, rejected: AiCredential): AiCredentialResult =
        issued.replace(providerId, rejected)

    /**
     * 捨棄換新之後又被拒絕的憑證，規則見 [IssuedAiCredentialSource.discard]
     *
     * @param providerId 供應商代碼
     * @param rejected 被拒絕的憑證
     * @throws CancellationException 呼叫端被取消時
     */
    public suspend fun discardIssued(providerId: String, rejected: AiCredential) {
        issued.discard(providerId, rejected)
    }
}
