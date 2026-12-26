@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.lookups.feeitems

import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.presentation.lookups.FakeLookupEdits
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.coroutines.ExperimentalCoroutinesApi

/** 測試費用項目表單：開啟時的內容、欄位修改、送出前的預檢、合併、費率捨入與捨棄確認 */
class FeeItemFormTest {

    /** 由測試決定結果的主檔操作；每個測試各有一個 */
    private val edits = FakeLookupEdits(feeCatalog)

    /** 三個百分比小數位的海外手續費 */
    private val overseasFee = makeFeeItemFixture("海外手續費", FeeCalculation.RATE, "0.03666")

    /** 只有海外手續費的主檔 */
    private val overseasCatalog = LookupCatalog(feeItems = listOf(overseasFee))

    /** 驗證新增表單開啟時是固定金額 0 元的空白表單 */
    @Test
    fun addingFeeItemForm_新開啟_草稿為預設值() {
        // Given / When
        val form = addingFeeItemForm(feeCatalog)

        // Then
        assertNull(form.originalName)
        assertEquals("", form.name)
        assertEquals(FeeCalculation.FIXED_AMOUNT, form.calculation)
        assertEquals(FeeRounding.UNROUNDED, form.rounding)
        assertEquals("0", form.value)
        assertFalse(form.appliesToNewOrders)
        assertFalse(form.showsRateBase)
        assertFalse(form.hasUnsavedChanges)
        assertTrue(form.canSubmit)
    }

    /** 驗證編輯比例費用時以百分比顯示預設值，而且沒有未儲存的變更 */
    @Test
    fun editingFeeItemForm_比例費用_預設值以百分比顯示() {
        // Given / When
        val form = editingFeeItemForm(platformFee, feeCatalog)

        // Then
        assertEquals("平台手續費", form.originalName)
        assertEquals("5", form.value)
        assertEquals(FeeRounding.ROUND_UP, form.rounding)
        assertTrue(form.showsRateBase)
        assertFalse(form.hasUnsavedChanges)
    }

    /** 驗證空白表單改動任何欄位都算未儲存的變更 */
    @Test
    fun hasUnsavedChanges_新增表單改動任一欄位_有變更() {
        // Given
        val empty = addingFeeItemForm(feeCatalog)
        val forms = listOf(
            empty.copy(name = " "),
            empty.copy(calculation = FeeCalculation.RATE),
            empty.copy(rateBase = FeeRateBase.FOREIGN_CARD_PAYMENT),
            empty.copy(rounding = FeeRounding.ROUND_UP),
            empty.copy(input = decimal("1")),
            empty.copy(appliesToNewOrders = true),
        )

        // When
        val changes = forms.map { it.hasUnsavedChanges }

        // Then
        assertEquals(List(forms.size) { true }, changes)
    }

    /** 驗證改成比例後顯示比例基準而數值不變，讀不懂的數值忽略 */
    @Test
    fun send_修改欄位_比例顯示比例基準且數值不變() = testFeeItems(edits) {
        // Given
        openAddingForm()
        sendToForm(FeeItemManagementIntent.NameChanged("刷卡")) { copy(name = "刷卡") }
        sendToForm(FeeItemManagementIntent.ValueChanged("12.50")) { copy(input = decimal("12.5")) }

        // When
        sendToForm(FeeItemManagementIntent.CalculationSelected(FeeCalculation.RATE)) {
            copy(calculation = FeeCalculation.RATE)
        }
        sendToForm(FeeItemManagementIntent.RateBaseSelected(FeeRateBase.FOREIGN_CARD_PAYMENT)) {
            copy(rateBase = FeeRateBase.FOREIGN_CARD_PAYMENT)
        }
        sendToForm(FeeItemManagementIntent.RoundingSelected(FeeRounding.ROUND_DOWN)) {
            copy(rounding = FeeRounding.ROUND_DOWN)
        }
        sendToForm(FeeItemManagementIntent.AppliesToNewOrdersChanged(true)) { copy(appliesToNewOrders = true) }
        sendToForm(FeeItemManagementIntent.ValueChanged("abc"))
        sendToForm(FeeItemManagementIntent.ValueChanged(""))

        // Then
        sendToForm(FeeItemManagementIntent.CalculationSelected(FeeCalculation.FIXED_AMOUNT)) {
            copy(calculation = FeeCalculation.FIXED_AMOUNT)
        }
    }

    // spectra-scenario: lookup-management / Invalid values keep the editor open
    /** 驗證名稱空白、費率超過百分之百與固定金額為負數時留在表單顯示原因，修改欄位後清掉原因 */
    @Test
    fun send_名稱或數值不合法_留在表單顯示原因且不寫入() = testFeeItems(edits) {
        // Given
        openAddingForm()
        sendToForm(FeeItemManagementIntent.NameChanged(" \n ")) { copy(name = " \n ") }

        // When / Then
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(rejection = FeeItemFormRejection.EmptyName) }
        sendToForm(FeeItemManagementIntent.NameChanged("手續費")) { copy(name = "手續費", rejection = null) }
        sendToForm(FeeItemManagementIntent.CalculationSelected(FeeCalculation.RATE)) {
            copy(calculation = FeeCalculation.RATE)
        }
        sendToForm(FeeItemManagementIntent.ValueChanged("120")) { copy(input = decimal("120")) }
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(rejection = FeeItemFormRejection.RateOutOfRange) }
        sendToForm(FeeItemManagementIntent.CalculationSelected(FeeCalculation.FIXED_AMOUNT)) {
            copy(calculation = FeeCalculation.FIXED_AMOUNT, rejection = null)
        }
        sendToForm(FeeItemManagementIntent.ValueChanged("-1")) { copy(input = decimal("-1")) }
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) {
            copy(rejection = FeeItemFormRejection.NegativeFixedAmount)
        }
        assertEquals(emptyList(), edits.writes)
    }

    /** 驗證新增時名稱和既有費用項目相同時留在表單 */
    @Test
    fun send_新增時名稱已存在_留在表單顯示原因() = testFeeItems(edits) {
        // Given
        openAddingForm()
        sendToForm(FeeItemManagementIntent.NameChanged(" 包材費 ")) { copy(name = " 包材費 ") }

        // When
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(rejection = FeeItemFormRejection.NameAlreadyUsed) }

        // Then
        assertEquals(emptyList(), edits.writes)
    }

    // spectra-scenario: lookup-management / Add a fee item
    /** 驗證新增固定金額且自動帶入的費用項目，名稱去掉頭尾空白後寫入並關閉表單 */
    @Test
    fun send_新增有效的費用項目_寫入後關閉表單() = testFeeItems(edits, loadedState(LookupCatalog())) {
        // Given
        openAddingForm(LookupCatalog())
        sendToForm(FeeItemManagementIntent.NameChanged(" 包材費 ")) { copy(name = " 包材費 ") }
        sendToForm(FeeItemManagementIntent.ValueChanged("30")) { copy(input = decimal("30")) }
        sendToForm(FeeItemManagementIntent.AppliesToNewOrdersChanged(true)) { copy(appliesToNewOrders = true) }

        // When
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(isSaving = true) }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        assertEquals(listOf(listOf<Any>("addFeeItem", packagingFee)), edits.writes)
    }

    // spectra-scenario: lookup-management / A rate with three percentage decimals
    /** 驗證輸入三位小數的百分比捨入到兩位再保存 */
    @Test
    fun send_比例超過兩位小數_捨入到百分比兩位() = testFeeItems(edits, loadedState(LookupCatalog())) {
        // Given
        openAddingForm(LookupCatalog())
        sendToForm(FeeItemManagementIntent.NameChanged("海外手續費")) { copy(name = "海外手續費") }
        sendToForm(FeeItemManagementIntent.CalculationSelected(FeeCalculation.RATE)) {
            copy(calculation = FeeCalculation.RATE)
        }
        sendToForm(FeeItemManagementIntent.ValueChanged("3.666")) { copy(input = decimal("3.666")) }

        // When
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(isSaving = true) }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        val saved = makeFeeItemFixture("海外手續費", FeeCalculation.RATE, "0.0367")
        assertEquals(listOf(listOf<Any>("addFeeItem", saved)), edits.writes)
    }

    // spectra-scenario: lookup-management / Changing the calculation of an entered value to a rate
    /** 驗證固定金額輸入三位小數後改成比例，儲存時捨入到百分比兩位 */
    @Test
    fun send_輸入後才改為比例_捨入到百分比兩位() = testFeeItems(edits, loadedState(LookupCatalog())) {
        // Given
        openAddingForm(LookupCatalog())
        sendToForm(FeeItemManagementIntent.NameChanged("海外手續費")) { copy(name = "海外手續費") }
        sendToForm(FeeItemManagementIntent.ValueChanged("3.666")) { copy(input = decimal("3.666")) }
        sendToForm(FeeItemManagementIntent.CalculationSelected(FeeCalculation.RATE)) {
            copy(calculation = FeeCalculation.RATE)
        }

        // When
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(isSaving = true) }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        val saved = makeFeeItemFixture("海外手續費", FeeCalculation.RATE, "0.0367")
        assertEquals(listOf(listOf<Any>("addFeeItem", saved)), edits.writes)
    }

    // spectra-scenario: lookup-management / A rate stored earlier is not rewritten
    /** 驗證只改名稱時三位百分比小數的既有費率維持原值 */
    @Test
    fun send_既有費率超過兩位小數只改名稱_維持原值() = testFeeItems(edits, loadedState(overseasCatalog)) {
        // Given
        openEditingForm(edits, overseasFee, overseasCatalog)
        assertFalse(editingFeeItemForm(overseasFee, overseasCatalog).hasUnsavedChanges)
        sendToForm(FeeItemManagementIntent.NameChanged("國外手續費")) { copy(name = "國外手續費") }

        // When
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(isSaving = true) }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        val renamed = overseasFee.copy(name = "國外手續費")
        assertEquals(
            listOf(listOf<Any>("updateFeeItem", overseasFee, renamed, FeeItemCollisionPolicy.REFUSE)),
            edits.writes,
        )
    }

    /** 驗證改動費率後改回相同數值維持原值，改成畫面顯示的兩位小數算未儲存的變更 */
    @Test
    fun candidate_既有費率改動後改回_維持原值() {
        // Given
        val form = editingFeeItemForm(overseasFee, overseasCatalog)

        // When
        val restored = form.copy(input = decimal("3.67")).copy(input = decimal("3.666"))
        val rounded = form.copy(input = decimal("3.67"))

        // Then
        assertEquals(overseasFee, restored.candidate())
        assertFalse(restored.hasUnsavedChanges)
        assertEquals(decimal("0.0367"), rounded.candidate().defaultValue)
        assertTrue(rounded.hasUnsavedChanges)
    }

    // spectra-scenario: lookup-management / A rate that rounds into the allowed range
    /** 驗證捨入後剛好百分之百的費率可以寫入 */
    @Test
    fun send_比例捨入後剛好百分之百_寫入() = testFeeItems(edits, loadedState(LookupCatalog())) {
        // Given
        openAddingForm(LookupCatalog())
        sendToForm(FeeItemManagementIntent.NameChanged("全額")) { copy(name = "全額") }
        sendToForm(FeeItemManagementIntent.CalculationSelected(FeeCalculation.RATE)) {
            copy(calculation = FeeCalculation.RATE)
        }
        sendToForm(FeeItemManagementIntent.ValueChanged("100.004")) { copy(input = decimal("100.004")) }

        // When
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(isSaving = true) }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        val saved = makeFeeItemFixture("全額", FeeCalculation.RATE, "1")
        assertEquals(listOf(listOf<Any>("addFeeItem", saved)), edits.writes)
    }

    // spectra-scenario: lookup-management / A fixed amount keeps its decimals
    /** 驗證固定金額超過兩位小數維持輸入值 */
    @Test
    fun send_固定金額超過兩位小數_維持原值() = testFeeItems(edits, loadedState(LookupCatalog())) {
        // Given
        openAddingForm(LookupCatalog())
        sendToForm(FeeItemManagementIntent.NameChanged("包材費")) { copy(name = "包材費") }
        sendToForm(FeeItemManagementIntent.ValueChanged("30.555")) { copy(input = decimal("30.555")) }

        // When
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(isSaving = true) }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        val saved = makeFeeItemFixture("包材費", FeeCalculation.FIXED_AMOUNT, "30.555")
        assertEquals(listOf(listOf<Any>("addFeeItem", saved)), edits.writes)
    }

    // spectra-scenario: lookup-management / A referenced fee item keeps its calculation
    /** 驗證被訂單來源引用的費用項目改計算方式時留在表單並列出訂單來源 */
    @Test
    fun send_被訂單來源引用時改算法_列出引用的訂單來源() = testFeeItems(edits) {
        // Given
        openEditingForm(edits, platformFee)
        sendToForm(FeeItemManagementIntent.CalculationSelected(FeeCalculation.FIXED_AMOUNT)) {
            copy(calculation = FeeCalculation.FIXED_AMOUNT)
        }

        // When
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) {
            copy(rejection = FeeItemFormRejection.CalculationLocked(listOf("蝦皮")))
        }

        // Then
        assertEquals(emptyList(), edits.writes)
    }

    // spectra-scenario: lookup-management / Merging fee items with different calculations is refused while referenced
    /** 驗證改名撞到被引用而且計算方式不同的費用項目時不詢問合併 */
    @Test
    fun send_撞名且算法不同被引用_拒絕且不詢問合併() {
        val platformShort = makeFeeItemFixture("平台費", FeeCalculation.FIXED_AMOUNT, "10")
        val catalog = LookupCatalog(listOf(shopee), feeItems = listOf(platformShort, platformFee))
        testFeeItems(edits, loadedState(catalog)) {
            // Given
            openEditingForm(edits, platformShort, catalog)
            sendToForm(FeeItemManagementIntent.NameChanged("平台手續費")) { copy(name = "平台手續費") }

            // When
            sendToForm(FeeItemManagementIntent.SaveButtonTapped) {
                copy(rejection = FeeItemFormRejection.CalculationLocked(listOf("蝦皮")))
            }

            // Then
            assertEquals(emptyList(), edits.writes)
        }
    }

    // spectra-scenario: lookup-management / A merge that would change a referenced calculation through the editor is refused
    /** 驗證撞名合併時同一次把算法改掉、而既有項目被引用時不詢問合併 */
    @Test
    fun send_撞名並改算法而既有項目被引用_拒絕且不詢問合併() {
        val platformShort = makeFeeItemFixture("平台費", FeeCalculation.RATE, "0.01")
        val catalog = LookupCatalog(listOf(shopee), feeItems = listOf(platformShort, platformFee))
        testFeeItems(edits, loadedState(catalog)) {
            // Given
            openEditingForm(edits, platformShort, catalog)
            sendToForm(FeeItemManagementIntent.NameChanged("平台手續費")) { copy(name = "平台手續費") }
            sendToForm(FeeItemManagementIntent.CalculationSelected(FeeCalculation.FIXED_AMOUNT)) {
                copy(calculation = FeeCalculation.FIXED_AMOUNT)
            }

            // When
            sendToForm(FeeItemManagementIntent.SaveButtonTapped) {
                copy(rejection = FeeItemFormRejection.CalculationLocked(listOf("蝦皮")))
            }

            // Then
            assertEquals(emptyList(), edits.writes)
        }
    }

    /** 驗證改名撞名可以合併時先詢問，取消後回到表單且不寫入 */
    @Test
    fun send_撞名可合併後取消_回到表單不寫入() = testFeeItems(edits) {
        // Given
        openEditingForm(edits, shippingFee)
        sendToForm(FeeItemManagementIntent.NameChanged("包材費")) { copy(name = "包材費") }
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(isMergeConfirmationPresented = true) }

        // When
        sendToForm(FeeItemManagementIntent.MergeCancelled) { copy(isMergeConfirmationPresented = false) }
        sendToForm(FeeItemManagementIntent.MergeUsingEditedConfirmed)

        // Then
        assertEquals(emptyList(), edits.writes)
    }

    /** 驗證確認合併並保留既有設定時，以保留既有設定的撞名處理寫入 */
    @Test
    fun send_確認合併並保留既有設定_送出保留既有的撞名處理() = testFeeItems(edits) {
        // Given
        openMergeConfirmation()

        // When
        sendToForm(FeeItemManagementIntent.MergeKeepingExistingConfirmed) {
            copy(isMergeConfirmationPresented = false, isSaving = true)
        }

        // Then
        receiveMerged(FeeItemCollisionPolicy.MERGE_KEEPING_EXISTING)
    }

    /** 驗證確認合併並改用新設定時，以改用新設定的撞名處理寫入 */
    @Test
    fun send_確認合併並改用新設定_送出改用新設定的撞名處理() = testFeeItems(edits) {
        // Given
        openMergeConfirmation()

        // When
        sendToForm(FeeItemManagementIntent.MergeUsingEditedConfirmed) {
            copy(isMergeConfirmationPresented = false, isSaving = true)
        }

        // Then
        receiveMerged(FeeItemCollisionPolicy.MERGE_USING_EDITED)
    }

    /** 驗證編輯時名稱沒有改變就以原名稱更新，不詢問合併 */
    @Test
    fun send_編輯時名稱不變_以原名稱更新() = testFeeItems(edits) {
        // Given
        openEditingForm(edits, shippingFee)
        sendToForm(FeeItemManagementIntent.AppliesToNewOrdersChanged(true)) { copy(appliesToNewOrders = true) }

        // When
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(isSaving = true) }

        // Then
        receive(SaveSucceeded) { copy(form = null) }
        val edited = shippingFee.copy(appliesToNewOrders = true)
        assertEquals(
            listOf<Any>("updateFeeItem", shippingFee, edited, FeeItemCollisionPolicy.REFUSE),
            edits.writes.last(),
        )
    }

    /** 驗證沒有變更時取消直接關閉，有變更時先確認，可以繼續編輯或捨棄 */
    @Test
    fun send_取消表單_有變更時先確認() = testFeeItems(edits) {
        // Given
        openAddingForm()
        send(FeeItemManagementIntent.CancelButtonTapped) { copy(form = null) }
        openAddingForm()
        sendToForm(FeeItemManagementIntent.NameChanged("x")) { copy(name = "x") }

        // When / Then
        sendToForm(FeeItemManagementIntent.DiscardConfirmed)
        sendToForm(FeeItemManagementIntent.CancelButtonTapped) { copy(isDiscardConfirmationPresented = true) }
        sendToForm(FeeItemManagementIntent.DiscardCancelled) { copy(isDiscardConfirmationPresented = false) }
        sendToForm(FeeItemManagementIntent.CancelButtonTapped) { copy(isDiscardConfirmationPresented = true) }
        send(FeeItemManagementIntent.DiscardConfirmed) { copy(form = null) }
    }

    /**
     * 開啟運費的編輯表單，改名成包材費並送出到詢問合併為止
     *
     * @receiver 測試工具
     */
    private fun FeeItemTester.openMergeConfirmation() {
        openEditingForm(edits, shippingFee)
        sendToForm(FeeItemManagementIntent.NameChanged("包材費")) { copy(name = "包材費") }
        sendToForm(FeeItemManagementIntent.SaveButtonTapped) { copy(isMergeConfirmationPresented = true) }
    }

    /**
     * 確認合併後的寫入完成並關閉表單
     *
     * @receiver 測試工具
     * @param policy 預期寫入時使用的撞名處理
     */
    private fun FeeItemTester.receiveMerged(policy: FeeItemCollisionPolicy) {
        receive(SaveSucceeded) { copy(form = null) }
        val edited = shippingFee.copy(name = "包材費")
        assertEquals(listOf<Any>("updateFeeItem", shippingFee, edited, policy), edits.writes.last())
    }
}
