package com.leoho.buyledger.shared.network

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlin.io.encoding.Base64

/** `shared/backend-contract/sealed-key.json`：和後端共用的金鑰對，憑證的樣本都以它密封 */
internal object SealedCredentialSample {

    /** 樣本的欄位 */
    private val fields = Json
        .parseToJsonElement(ContractSamples.read("sealed-key.json"))
        .jsonObject
        .mapValues { it.value.jsonPrimitive.content }

    /** 樣本的憑證明文，不是真的 */
    val plaintext: String = fields.getValue("plaintext")

    /**
     * 建立樣本的金鑰對，取代每次請求新產生的
     *
     * @return 解得開憑證樣本的金鑰對
     */
    fun keyPair(): AiCredentialKeyPair = AiCredentialKeyPair(Base64.decode(fields.getValue("privateKey")))
}
