package com.leoho.buyledger.shared.network

import com.leoho.buyledger.shared.capabilities.SecretText
import kotlin.experimental.xor
import kotlin.io.encoding.Base64
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals

/** 以契約的樣本測試 [AiCredentialKeyPair]；樣本的金鑰與明文都不是真的 */
class AiCredentialKeyPairTest {

    /** 和後端共用的樣本 */
    private val sample = SealedCredentialSample.load()

    /** 樣本的供應商代碼，在 `info` 的最後一段 */
    private val providerId = sample.info.substringAfterLast("/")

    // spectra-scenario: api-key-handling / Opening the shared sample
    /** 驗證由樣本的私鑰導出請求使用的公鑰，並解出樣本的明文 */
    @Test
    fun open_契約的樣本_公鑰相同並解出明文() {
        // Given
        val keyPair = AiCredentialKeyPair(Base64.decode(sample.privateKey))

        // When
        val opened = keyPair.open(sample.sealedKey, providerId)

        // Then
        assertEquals(sample.publicKey, keyPair.publicKey)
        assertEquals(SecretText(sample.plaintext), opened)
    }

    /** 驗證換成另一把私鑰或另一個供應商時解不開，也不丟出例外 */
    @Test
    fun open_私鑰或供應商不同_解不開() {
        // Given
        val keyPair = AiCredentialKeyPair(Base64.decode(sample.privateKey))
        val otherKeyPair = AiCredentialKeyPair.generate()

        // When
        val opened = listOf(
            otherKeyPair.open(sample.sealedKey, providerId),
            keyPair.open(sample.sealedKey, "openai"),
            keyPair.open(sample.sealedKey, ""),
        )

        // Then
        assertEquals(listOf(null, null, null), opened)
    }

    /** 驗證密封的內容任何一段被改過、長度不足或不是契約的 Base64 時解不開，也不丟出例外 */
    @Test
    fun open_密封的內容不同_解不開() {
        // Given
        val keyPair = AiCredentialKeyPair(Base64.decode(sample.privateKey))
        val sealed = Base64.decode(sample.sealedKey)
        val changedKeys = mapOf(
            "改過封裝金鑰" to Base64.encode(sealed.flippingBit(0)),
            "改過密文" to Base64.encode(sealed.flippingBit(32)),
            "改過驗證標籤" to Base64.encode(sealed.flippingBit(sealed.lastIndex)),
            "少最後一個 byte" to Base64.encode(sealed.copyOf(sealed.size - 1)),
            "只有封裝金鑰" to Base64.encode(sealed.copyOf(32)),
            "比封裝金鑰短" to Base64.encode(sealed.copyOf(31)),
            "空的" to "",
            "沒有補齊" to sample.sealedKey.trimEnd('='),
            "網址用的字母表" to sample.sealedKey.replace('+', '-').replace('/', '_'),
            "結尾換行" to sample.sealedKey + "\n",
        )

        // When
        val readable = changedKeys.filterValues { keyPair.open(it, providerId) != null }

        // Then
        assertEquals(emptySet(), readable.keys)
    }

    /** 驗證連續兩次產生的公鑰不同，而且都是 32 bytes */
    @Test
    fun generate_連續兩次_公鑰不同() {
        // When
        val first = AiCredentialKeyPair.generate().publicKey
        val second = AiCredentialKeyPair.generate().publicKey

        // Then
        assertNotEquals(first, second)
        assertEquals(listOf(32, 32), listOf(first, second).map { Base64.decode(it).size })
    }

    /**
     * 改變一個 byte 的最低位元
     *
     * @receiver 原本的內容，不會改變
     * @param index 要改的位置
     * @return 改過的複本
     */
    private fun ByteArray.flippingBit(index: Int): ByteArray = copyOf().also { it[index] = it[index] xor 1 }
}
