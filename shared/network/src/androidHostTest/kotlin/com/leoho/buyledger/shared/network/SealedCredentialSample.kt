package com.leoho.buyledger.shared.network

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlin.io.encoding.Base64

/**
 * `shared/backend-contract/sealed-key.json`：和後端共用的金鑰對，憑證的樣本都以它密封
 *
 * @property privateKey 32 bytes 私鑰的 Base64
 * @property publicKey 32 bytes 公鑰的 Base64
 * @property info 加密時的 `info`
 * @property sealedKey 密封後的內容
 * @property plaintext 密封的憑證明文，不是真的
 */
@Serializable
internal class SealedCredentialSample(
    val privateKey: String,
    val publicKey: String,
    val info: String,
    val sealedKey: String,
    val plaintext: String,
) {

    /**
     * 建立樣本的金鑰對，取代每次請求新產生的
     *
     * @return 解得開憑證樣本的金鑰對
     */
    fun keyPair(): AICredentialKeyPair = AICredentialKeyPair(Base64.decode(privateKey))

    /** 讀取樣本檔 */
    companion object {

        /**
         * 讀取樣本
         *
         * @param contract 契約的樣本檔
         * @return `sealed-key.json` 的內容
         */
        fun load(contract: ContractSamples = ContractSamples()): SealedCredentialSample =
            Json.decodeFromString(contract.read("sealed-key.json"))
    }
}
