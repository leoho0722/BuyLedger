package com.leoho.buyledger.shared.network

import com.google.crypto.tink.InsecureSecretKeyAccess
import com.google.crypto.tink.hybrid.HpkeParameters
import com.google.crypto.tink.hybrid.HpkePrivateKey
import com.google.crypto.tink.hybrid.HpkePublicKey
import com.google.crypto.tink.hybrid.subtle.HpkeDecrypt
import com.google.crypto.tink.subtle.X25519
import com.google.crypto.tink.util.Bytes
import com.google.crypto.tink.util.SecretBytes
import com.leoho.buyledger.shared.capabilities.SecretText
import java.security.GeneralSecurityException
import kotlin.io.encoding.Base64

/**
 * 取得一次 AI 憑證使用的 X25519 金鑰對
 *
 * 每次取得憑證都以 [generate] 產生新的一組。私鑰只留在記憶體，也沒有讀取它的方法；
 * 加密的方式見 `shared/backend-contract/README.md`「AI 摘要憑證的加密」
 *
 * @param privateKeyBytes 32 bytes 的私鑰
 * @throws GeneralSecurityException [privateKeyBytes] 不是 32 bytes 時
 */
internal class AiCredentialKeyPair(privateKeyBytes: ByteArray) {

    /** 請求使用的公鑰，32 bytes 的 Base64 */
    val publicKey: String

    /** [open] 使用的私鑰 */
    private val privateKey: HpkePrivateKey

    init {
        val publicKeyBytes = X25519.publicFromPrivate(privateKeyBytes)
        publicKey = Base64.encode(publicKeyBytes)
        privateKey = HpkePrivateKey.create(
            HpkePublicKey.create(parameters, Bytes.copyFrom(publicKeyBytes), null),
            SecretBytes.copyFrom(privateKeyBytes, InsecureSecretKeyAccess.get()),
        )
    }

    /**
     * 解開後端密封的憑證
     *
     * @param sealedKey 回應的 `sealedKey`
     * @param providerId 請求的供應商代碼，加密時綁在 `info`
     * @return 供應商的憑證；不是合法的 Base64，或內容、公鑰與供應商任何一項和加密時不同時為 `null`
     */
    fun open(sealedKey: String, providerId: String): SecretText? = try {
        val info = "buyledger/v1/ai-credentials/$providerId".encodeToByteArray()
        SecretText(HpkeDecrypt.create(privateKey).decrypt(Base64.decode(sealedKey), info).decodeToString())
    } catch (_: GeneralSecurityException) {
        null
    } catch (_: IllegalArgumentException) {
        // Base64 的寫法不對
        null
    }

    /** 產生金鑰對與加密的方式 */
    companion object {

        /** 契約的演算法；`NO_PREFIX` 表示密文前面沒有 Tink 自己的識別碼 */
        private val parameters: HpkeParameters = HpkeParameters
            .builder()
            .setVariant(HpkeParameters.Variant.NO_PREFIX)
            .setKemId(HpkeParameters.KemId.DHKEM_X25519_HKDF_SHA256)
            .setKdfId(HpkeParameters.KdfId.HKDF_SHA256)
            .setAeadId(HpkeParameters.AeadId.AES_256_GCM)
            .build()

        /**
         * 以系統的安全亂數產生新的金鑰對
         *
         * @return 每次都不同的金鑰對
         */
        fun generate(): AiCredentialKeyPair = AiCredentialKeyPair(X25519.generatePrivateKey())
    }
}
