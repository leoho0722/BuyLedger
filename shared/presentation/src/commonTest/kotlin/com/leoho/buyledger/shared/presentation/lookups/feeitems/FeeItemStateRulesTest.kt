package com.leoho.buyledger.shared.presentation.lookups.feeitems

import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試費用項目管理畫面只改狀態的規則 */
class FeeItemStateRulesTest {

    /** 名稱以單一字元寫成的費用項目 */
    private val composed = makeFeeItemFixture("Caf\u00e9", FeeCalculation.FIXED_AMOUNT, "10")

    /** 和 [composed] 同名，但以字母加組合符號寫成的費用項目 */
    private val decomposed = makeFeeItemFixture("Cafe\u0301", FeeCalculation.FIXED_AMOUNT, "20")

    /** 同一個名稱有兩種寫法的主檔 */
    private val spellings = LookupCatalog(feeItems = listOf(composed, decomposed))

    /** 驗證同名但 Unicode 寫法不同時，開啟的是逐字相同的那一筆 */
    @Test
    fun opening_同名但寫法不同_開啟逐字相同的那一筆() {
        // Given
        val state = loadedState(spellings)

        // When
        val opened = state.opening(decomposed.name, readResult(spellings))

        // Then
        assertEquals(state.withEditForm(editingFeeItemForm(decomposed, spellings)), opened)
    }

    /** 驗證同名但 Unicode 寫法不同時，載入最新內容換成逐字相同的那一筆 */
    @Test
    fun replacingBase_同名但寫法不同_換成逐字相同的那一筆() {
        // Given
        val form = editingFeeItemForm(decomposed, spellings).copy(problem = LookupFormProblem.CHANGED_ELSEWHERE)
        val state = loadedState(spellings).withEditForm(form)

        // When
        val replaced = state.replacingBase(decomposed.name, readResult(spellings))

        // Then
        assertEquals(state.withEditForm(editingFeeItemForm(decomposed, spellings)), replaced)
    }

    /** 驗證刪除確認開著時不開啟編輯表單 */
    @Test
    fun opening_刪除確認開著_不變() {
        // Given
        val state = loadedState().copy(deletionCandidate = "包材費")

        // When
        val opened = state.opening("運費", readResult(feeCatalog))

        // Then
        assertEquals(state, opened)
    }

    /** 驗證訂單來源讀取失敗時，表單與清單的主檔換成最新的費用項目，仍保留引用費用項目的訂單來源 */
    @Test
    fun receiving_訂單來源讀取失敗_保留原本的訂單來源() {
        // Given
        val state = loadedState().withEditForm(editingFeeItemForm(platformFee, feeCatalog))
        val feeItems = listOf(packagingFee, platformFee)
        val result = LookupCatalogReadResult(
            LookupCatalog(feeItems = feeItems),
            mapOf(LookupCatalogKind.ORDER_SOURCE to PersistenceFailure.DatabaseUnavailable),
        )

        // When
        val received = state.receiving(result, feeItemCollator)

        // Then
        val expected = feeCatalog.copy(feeItems = feeItems)
        assertEquals(loadedState(expected).withEditForm(editingFeeItemForm(platformFee, expected)), received)
    }
}
