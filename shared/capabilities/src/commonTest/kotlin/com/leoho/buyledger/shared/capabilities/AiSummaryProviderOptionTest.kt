package com.leoho.buyledger.shared.capabilities

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/** 測試 AI 摘要的供應商目錄 */
class AiSummaryProviderOptionTest {

    /** 驗證供應商的代碼不重複 */
    @Test
    fun all_每個供應商_代碼不重複() {
        // When
        val ids = AiSummaryProviderOption.all.map { it.id }

        // Then
        assertEquals(ids.distinct(), ids)
    }

    /** 驗證帳號名稱和已經發佈的相同，改掉就找不到使用者存過的金鑰 */
    @Test
    fun credentialAccount_每個供應商_和發佈的名稱相同() {
        // When
        val accounts = AiSummaryProviderOption.all.map { it.credentialAccount }

        // Then
        assertEquals(listOf("anthropic"), accounts)
    }

    /** 驗證依代碼找到供應商，認不得的代碼沒有結果 */
    @Test
    fun find_認得與認不得的代碼_依目錄回傳() {
        // When / Then
        assertEquals(AiSummaryProviderOption.ANTHROPIC, AiSummaryProviderOption.find("anthropic"))
        assertEquals(AiSummaryProviderOption.ANTHROPIC, AiSummaryProviderOption.defaultOption)
        assertNull(AiSummaryProviderOption.find("Anthropic"))
    }
}
