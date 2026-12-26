package com.leoho.buyledger.shared.presentation.lookups.ordersources

import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試訂單來源管理畫面只改狀態的規則 */
class OrderSourceStateRulesTest {

    /** 名稱以單一字元寫成的訂單來源 */
    private val composed = OrderSourceInfo("Caf\u00e9", emptyList(), emptyList())

    /** 和 [composed] 同名，但以字母加組合符號寫成的訂單來源 */
    private val decomposed = OrderSourceInfo("Cafe\u0301", listOf(feeValue("Alpha", "0.05")), emptyList())

    /** 同一個名稱有兩種寫法的主檔 */
    private val spellings = LookupCatalog(
        orderSourceInfos = listOf(composed, decomposed),
        feeItems = listOf(alpha),
    )

    /** 驗證同名但 Unicode 寫法不同時，開啟的是逐字相同的那一筆 */
    @Test
    fun opening_同名但寫法不同_開啟逐字相同的那一筆() {
        // Given
        val state = loadedSources(spellings)

        // When
        val opened = state.opening(decomposed.name, sourceReadResult(spellings), orderSourceCollator)

        // Then
        assertEquals(editingSources(decomposed, spellings), opened)
    }

    /** 驗證同名但 Unicode 寫法不同時，載入最新內容換成逐字相同的那一筆 */
    @Test
    fun replacingBase_同名但寫法不同_換成逐字相同的那一筆() {
        // Given
        val state = editingSources(decomposed, spellings)
            .updatingEditForm { copy(problem = LookupFormProblem.CHANGED_ELSEWHERE) }

        // When
        val replaced = state.replacingBase(decomposed.name, sourceReadResult(spellings), orderSourceCollator)

        // Then
        assertEquals(editingSources(decomposed, spellings), replaced)
    }

    /** 驗證刪除確認開著時不開啟編輯表單 */
    @Test
    fun opening_刪除確認開著_不變() {
        // Given
        val state = loadedSources().copy(deletionCandidate = "Insta")

        // When
        val opened = state.opening("Shop", sourceReadResult(sourceCatalog), orderSourceCollator)

        // Then
        assertEquals(state, opened)
    }
}
