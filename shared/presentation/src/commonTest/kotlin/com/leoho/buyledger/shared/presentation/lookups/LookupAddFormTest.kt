package com.leoho.buyledger.shared.presentation.lookups

import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.domain.LookupItemAddition
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull

/** 測試三個主檔管理畫面共用的新增表單規則 */
class LookupAddFormTest {

    /** 驗證能不能送出與有沒有未儲存的輸入；只有付款方式把空白與分類算成輸入 */
    @Test
    fun canSubmit與hasUnsavedChanges_各種輸入_依主檔種類判斷() {
        // Given
        val name = emptyLookupAddForm(hasClassification = false)
        val payment = emptyLookupAddForm(hasClassification = true)
        val forms = listOf(
            name,
            name.copy(name = " \n"),
            name.copy(name = " 零食 "),
            payment,
            payment.copy(name = " "),
            payment.copy(isCardless = true),
            payment.copy(isBankTransfer = true),
            payment.copy(name = "匯款"),
        )

        // When
        val results = forms.map { it.canSubmit to it.hasUnsavedChanges }

        // Then
        val expected = listOf(
            false to false,
            false to false,
            true to true,
            false to false,
            false to true,
            false to true,
            false to true,
            true to true,
        )
        assertEquals(expected, results)
    }

    /** 驗證名稱去掉頭尾空白，沒有分類的主檔不帶分類 */
    @Test
    fun addition_名稱有頭尾空白_去掉空白且分類只給付款方式() {
        // Given
        val payment = emptyLookupAddForm(hasClassification = true).copy(name = " 匯款\n", isBankTransfer = true)

        // When
        val additions = listOf(payment, payment.copy(hasClassification = false)).map { it.addition }

        // Then
        val expected = listOf(true, false).map { isBankTransfer ->
            LookupItemAddition("匯款", PaymentMethodFlags(isCardless = false, isBankTransfer = isBankTransfer))
        }
        assertEquals(expected, additions)
    }

    /** 驗證存檔途中不能關閉，有輸入時先確認，沒有輸入時直接關閉 */
    @Test
    fun closing_各種狀態_存檔中不變而有輸入時先確認() {
        // Given
        val empty = emptyLookupAddForm(hasClassification = false)
        val typed = empty.copy(name = "零食")
        val saving = typed.saving()

        // When
        val closed = empty.closing()
        val confirming = typed.closing()
        val unchanged = saving.closing()

        // Then
        assertNull(closed)
        assertEquals(typed.copy(isDiscardConfirmationPresented = true), confirming)
        assertEquals(saving, unchanged)
        assertFalse(saving.canSubmit)
    }

    /** 驗證失敗後保留輸入並可以再次送出，重新送出時清掉原因 */
    @Test
    fun failed_存檔失敗後再送出_保留輸入並清掉原因() {
        // Given
        val saving = emptyLookupAddForm(hasClassification = false).copy(name = "零食").saving()

        // When
        val failed = saving.failed(LookupFormProblem.SAVE_FAILED)
        val retrying = failed.saving()

        // Then
        assertEquals(saving.copy(isSaving = false, problem = LookupFormProblem.SAVE_FAILED), failed)
        assertEquals(saving, retrying)
    }

    /** 驗證開始存檔時收起捨棄確認，存檔途中不會因為確認捨棄而關閉 */
    @Test
    fun saving_正在確認捨棄_收起捨棄確認() {
        // Given
        val typed = emptyLookupAddForm(hasClassification = false).copy(name = "零食")

        // When
        val saving = typed.copy(isDiscardConfirmationPresented = true).saving()

        // Then
        assertEquals(typed.copy(isSaving = true), saving)
    }
}
