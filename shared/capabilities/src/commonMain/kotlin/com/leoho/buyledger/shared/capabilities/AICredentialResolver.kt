package com.leoho.buyledger.shared.capabilities

import kotlin.coroutines.cancellation.CancellationException

/**
 * 決定 AI 摘要要用哪一個憑證：先用使用者自己的金鑰，沒有時才用後端發放的
 *
 * @property ownKeys 保存使用者自己的金鑰的安全儲存
 * @property issued 後端發放的憑證
 */
public class AICredentialResolver(
    private val ownKeys: SecureCredentialStorage,
    private val issued: IssuedAICredentialSource,
) {

    /**
     * 取得一個供應商的憑證；有使用者自己的金鑰時不向後端取得
     *
     * 讀不出使用者自己的金鑰時視為沒有
     *
     * @param providerId 供應商代碼
     * @return 憑證或失敗的類別；目錄沒有這個供應商時是 [AICredentialResult.NotOffered]
     * @throws CancellationException 呼叫端被取消時
     */
    public suspend fun resolve(providerId: String): AICredentialResult {
        val provider = AISummaryProviderOption.find(providerId) ?: return AICredentialResult.NotOffered
        return ownCredential(provider) ?: issued.obtain(providerId)
    }

    /**
     * 只取得使用者自己的金鑰，不向後端取得；用在後端不再提供這個供應商時
     *
     * @param providerId 供應商代碼
     * @return 自己的金鑰；沒有、讀不出來或目錄沒有這個供應商時是 [AICredentialResult.NotOffered]
     * @throws CancellationException 呼叫端被取消時
     */
    public suspend fun resolveOwn(providerId: String): AICredentialResult =
        AISummaryProviderOption.find(providerId)?.let { ownCredential(it) } ?: AICredentialResult.NotOffered

    /**
     * 供應商拒絕後端發放的憑證之後換一個新的，規則見 [IssuedAICredentialSource.replace]
     *
     * @param providerId 供應商代碼
     * @param rejected 被拒絕的憑證
     * @return 新的憑證或失敗的類別
     * @throws CancellationException 呼叫端被取消時
     */
    public suspend fun replaceIssued(providerId: String, rejected: AICredential): AICredentialResult =
        issued.replace(providerId, rejected)

    /**
     * 捨棄換新之後又被拒絕的憑證，規則見 [IssuedAICredentialSource.discard]
     *
     * @param providerId 供應商代碼
     * @param rejected 被拒絕的憑證
     * @throws CancellationException 呼叫端被取消時
     */
    public suspend fun discardIssued(providerId: String, rejected: AICredential) {
        issued.discard(providerId, rejected)
    }

    /**
     * 讀取使用者自己的金鑰
     *
     * @param provider 供應商
     * @return 自己的金鑰；沒有或讀不出來時為 `null`
     * @throws CancellationException 呼叫端被取消時
     */
    private suspend fun ownCredential(provider: AISummaryProviderOption): AICredentialResult.Available? =
        ownKeys.readOrNull(provider.credentialAccount)?.let { key ->
            AICredentialResult.Available(AICredential(AICredentialType.API_KEY, key), AICredentialOrigin.OWN)
        }
}
