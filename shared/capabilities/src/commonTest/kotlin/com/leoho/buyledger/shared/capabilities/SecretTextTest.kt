package com.leoho.buyledger.shared.capabilities

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotEquals

/** 測試 [SecretText] 只在明確讀取時交出原文 */
class SecretTextTest {

    /** 假的金鑰原文 */
    private val plainText = "sk-fake-secret-123"

    /** 驗證明確讀取時取得原文 */
    @Test
    fun reveal_任何內容_回傳原文() {
        // Given
        val secret = SecretText(plainText)

        // When
        val revealed = secret.reveal()

        // Then
        assertEquals(plainText, revealed)
    }

    /** 驗證印出的字串不含原文 */
    @Test
    fun toString_任何內容_不含原文() {
        // Given
        val secret = SecretText(plainText)

        // When
        val printed = listOf(secret.toString(), "$secret", listOf(secret).toString())

        // Then
        printed.forEach { assertFalse(plainText in it, it) }
    }

    // spectra-scenario: shared-presentation-store / A built-in key in a test failure
    // spectra-scenario: shared-presentation-store / An issued credential in a test failure
    /** 驗證帶有金鑰的請求印出時，看不到金鑰與指令的內容 */
    @Test
    fun toString_帶金鑰的摘要請求_不含金鑰與指令() {
        // Given
        val prompt = "王小明的訂單"
        val request = AiSummaryRequest(
            prompt = prompt,
            providerId = AiSummaryProviderOption.ANTHROPIC.id,
            model = AiSummaryProviderOption.ANTHROPIC.defaultModel,
            apiKey = SecretText(plainText),
        )

        // When
        val printed = request.toString()

        // Then
        assertFalse(plainText in printed, printed)
        assertFalse(prompt in printed, printed)
    }

    /** 驗證以原文判斷是否相同 */
    @Test
    fun equals_原文相同與不同_依原文判斷() {
        // Given
        val secret = SecretText(plainText)

        // When / Then
        assertEquals(SecretText(plainText), secret)
        assertEquals(SecretText(plainText).hashCode(), secret.hashCode())
        assertNotEquals(SecretText("another"), secret)
    }
}
