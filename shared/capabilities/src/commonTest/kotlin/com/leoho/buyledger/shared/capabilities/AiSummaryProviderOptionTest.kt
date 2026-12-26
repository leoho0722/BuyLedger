package com.leoho.buyledger.shared.capabilities

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/** 測試 AI 摘要的供應商目錄 */
class AiSummaryProviderOptionTest {

    /** 驗證每個供應商的預設模型是第一個候選模型，代碼不重複 */
    @Test
    fun all_每個供應商_預設模型是第一個候選模型() {
        // Given
        val providers = AiSummaryProviderOption.all

        // When
        val firstCandidates = providers.map { it.candidateModels.first() }

        // Then
        assertEquals(providers.map { it.defaultModel }, firstCandidates)
        assertEquals(providers.size, providers.map { it.id }.toSet().size)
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
