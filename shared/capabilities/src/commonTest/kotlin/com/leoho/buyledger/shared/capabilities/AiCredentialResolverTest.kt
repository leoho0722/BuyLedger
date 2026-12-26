package com.leoho.buyledger.shared.capabilities

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/** 測試 [AiCredentialResolver] 依供應商目錄讀取金鑰 */
class AiCredentialResolverTest {

    /** 被讀取過的金鑰名稱 */
    private val requestedNames = mutableListOf<String>()

    /** 驗證依供應商目錄的金鑰名稱讀取內建金鑰 */
    @Test
    fun resolve_有內建金鑰_回傳金鑰() {
        // Given
        val resolver = AiCredentialResolver(makeReader(SecretText("fake-key")))

        // When
        val secret = resolver.resolve("anthropic")

        // Then
        assertEquals(SecretText("fake-key"), secret)
        assertEquals(listOf("ANTHROPIC_API_KEY"), requestedNames)
    }

    /** 驗證沒有設定金鑰時沒有結果 */
    @Test
    fun resolve_沒有內建金鑰_回傳null() {
        // Given
        val resolver = AiCredentialResolver(makeReader(secret = null))

        // When
        val secret = resolver.resolve("anthropic")

        // Then
        assertNull(secret)
        assertEquals(listOf("ANTHROPIC_API_KEY"), requestedNames)
    }

    /** 驗證目錄沒有的供應商不讀取任何金鑰 */
    @Test
    fun resolve_供應商不存在_回傳null() {
        // Given
        val resolver = AiCredentialResolver(makeReader(SecretText("fake-key")))

        // When
        val secret = resolver.resolve("openai")

        // Then
        assertNull(secret)
        assertEquals(emptyList(), requestedNames)
    }

    /**
     * 建立固定回傳同一把金鑰並記下名稱的讀取器
     *
     * @param secret 要回傳的金鑰；沒有設定時為 `null`
     * @return 讀取器
     */
    private fun makeReader(secret: SecretText?): BuiltInCredentialReader = object : BuiltInCredentialReader {
        override fun read(name: String): SecretText? {
            requestedNames += name
            return secret
        }
    }
}
