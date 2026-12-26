package com.leoho.buyledger.shared.capabilities

/**
 * 決定 AI 摘要要用哪一把金鑰
 *
 * @property reader 平台的內建金鑰
 */
public class AiCredentialResolver(private val reader: BuiltInCredentialReader) {

    /**
     * 取得一個供應商的金鑰
     *
     * @param providerId 供應商代碼
     * @return 金鑰；目錄沒有這個供應商或沒有設定金鑰時為 `null`
     */
    public fun resolve(providerId: String): SecretText? =
        AiSummaryProviderOption.find(providerId)?.let { reader.read(it.credentialName) }
}
