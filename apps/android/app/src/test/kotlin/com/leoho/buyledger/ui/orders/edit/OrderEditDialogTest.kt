package com.leoho.buyledger.ui.orders.edit

import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhase
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditProblem
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/** 測試訂單表單同時有幾件事要顯示時，先顯示哪一個確認框或通知 */
class OrderEditDialogTest {

    /** 驗證依序處理時，草稿沒有還原的說明最先，確認捨棄先於失敗的通知 */
    @Test
    fun orderEditDialog_全部都要顯示_依固定的順序() {
        // Given
        val idle = sampleOrderEditContent(OrderEditPhase.Editing)
        val failed = idle.copy(problem = OrderEditProblem.OPTION_NOT_ADDED)
        val busy = failed.copy(isDiscardConfirmationPresented = true)

        // When
        val dialogs = listOf(
            orderEditDialog(busy, isDraftLost = true),
            orderEditDialog(busy, isDraftLost = false),
            orderEditDialog(failed, isDraftLost = false),
            orderEditDialog(idle, isDraftLost = false),
        )

        // Then
        val expected = listOf(
            OrderEditDialog.LostDraft,
            OrderEditDialog.DiscardConfirmation,
            OrderEditDialog.Failure(OrderEditProblem.OPTION_NOT_ADDED),
            null,
        )
        assertEquals(expected, dialogs)
    }

    /** 驗證表單還在讀取時就說明草稿沒有還原，不等內容讀好 */
    @Test
    fun orderEditDialog_讀取中而且草稿沒有還原_顯示說明() {
        // Given
        val content = sampleOrderEditContent(OrderEditPhase.Loading).copy(editor = null)

        // When
        val dialog = orderEditDialog(content, isDraftLost = true)

        // Then
        assertEquals(OrderEditDialog.LostDraft, dialog)
    }

    /** 驗證開始儲存之後不再詢問是否捨棄 */
    @Test
    fun orderEditDialog_儲存中_不詢問是否捨棄() {
        // Given
        val content = sampleOrderEditContent(OrderEditPhase.Saving).copy(isDiscardConfirmationPresented = true)

        // When
        val dialog = orderEditDialog(content, isDraftLost = false)

        // Then
        assertNull(dialog)
    }
}
