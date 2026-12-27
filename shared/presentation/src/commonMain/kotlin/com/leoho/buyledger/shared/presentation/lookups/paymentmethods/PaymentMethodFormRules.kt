package com.leoho.buyledger.shared.presentation.lookups.paymentmethods

import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.domain.paymentMethodFlags
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.lookups.firstNamed

/**
 * 清單的每一列；同名的項目都顯示第一筆的分類
 *
 * @return 依主檔順序排列的列
 */
internal fun LookupCatalog.paymentMethodRows(): List<PaymentMethodRow> = paymentMethods.map { method ->
    val flags = paymentMethodFlags(method.name)
    PaymentMethodRow(method.name, flags.isCardless, flags.isBankTransfer)
}

/**
 * 編輯表單的基底
 *
 * @param name 要編輯的名稱
 * @return 以 [firstNamed] 找到的付款方式；沒有時為 `null`
 */
internal fun LookupCatalog.editablePaymentMethod(name: String): PaymentMethodInfo? =
    paymentMethods.firstNamed(name) { it.name }

/**
 * 剛開啟的編輯表單
 *
 * @param base 讀到的付款方式
 * @return 輸入等於 [base] 的表單
 */
internal fun editForm(base: PaymentMethodInfo): PaymentMethodEditForm = PaymentMethodEditForm(
    originalName = base.name,
    originalIsCardless = base.flags.isCardless,
    originalIsBankTransfer = base.flags.isBankTransfer,
    name = base.name,
    isCardless = base.flags.isCardless,
    isBankTransfer = base.flags.isBankTransfer,
    isSaving = false,
    isDiscardConfirmationPresented = false,
    correction = null,
    problem = null,
)

/** 是否正在存檔 */
internal val PaymentMethodManagementForm.isSaving: Boolean
    get() = when (this) {
        is PaymentMethodManagementForm.Add -> form.isSaving
        is PaymentMethodManagementForm.Edit -> form.isSaving
    }

/** 是否正在確認捨棄輸入 */
internal val PaymentMethodManagementForm.isConfirmingDiscard: Boolean
    get() = when (this) {
        is PaymentMethodManagementForm.Add -> form.isDiscardConfirmationPresented
        is PaymentMethodManagementForm.Edit -> form.isDiscardConfirmationPresented
    }

/**
 * 換掉輸入中的名稱；存檔途中不變
 *
 * @param name 新的輸入
 * @return 新的表單
 */
internal fun PaymentMethodManagementForm.withName(name: String): PaymentMethodManagementForm = when (this) {
    is PaymentMethodManagementForm.Add ->
        if (isSaving) this else PaymentMethodManagementForm.Add(form.copy(name = name))
    is PaymentMethodManagementForm.Edit -> if (isSaving) this else withEdit { it.copy(name = name) }
}

/**
 * 換掉無卡分類；存檔途中不變
 *
 * @param isOn 開關是否開啟
 * @return 新的表單
 */
internal fun PaymentMethodManagementForm.withCardless(isOn: Boolean): PaymentMethodManagementForm = when (this) {
    is PaymentMethodManagementForm.Add ->
        if (isSaving) this else PaymentMethodManagementForm.Add(form.copy(isCardless = isOn))
    is PaymentMethodManagementForm.Edit -> if (isSaving) this else withEdit { it.copy(isCardless = isOn) }
}

/**
 * 換掉銀行匯款分類；存檔途中不變
 *
 * @param isOn 開關是否開啟
 * @return 新的表單
 */
internal fun PaymentMethodManagementForm.withBankTransfer(isOn: Boolean): PaymentMethodManagementForm = when (this) {
    is PaymentMethodManagementForm.Add ->
        if (isSaving) this else PaymentMethodManagementForm.Add(form.copy(isBankTransfer = isOn))
    is PaymentMethodManagementForm.Edit -> if (isSaving) this else withEdit { it.copy(isBankTransfer = isOn) }
}

/**
 * 改變編輯表單；新增表單不變
 *
 * @param change 由目前的編輯表單算出新的
 * @return 新的表單
 */
internal fun PaymentMethodManagementForm.withEdit(
    change: (PaymentMethodEditForm) -> PaymentMethodEditForm,
): PaymentMethodManagementForm = when (this) {
    is PaymentMethodManagementForm.Add -> this
    is PaymentMethodManagementForm.Edit -> PaymentMethodManagementForm.Edit(change(form))
}

/**
 * 使用者要求關閉表單
 *
 * @return 還不能關閉時的表單：存檔途中不變，有未儲存的輸入時顯示確認；可以關閉時是 `null`
 */
internal fun PaymentMethodManagementForm.closing(): PaymentMethodManagementForm? = if (isSaving) {
    this
} else {
    when (this) {
        is PaymentMethodManagementForm.Add -> form.closing()?.let(PaymentMethodManagementForm::Add)
        is PaymentMethodManagementForm.Edit ->
            if (form.hasUnsavedChanges) withEdit { it.copy(isDiscardConfirmationPresented = true) } else null
    }
}

/**
 * 使用者選擇繼續編輯
 *
 * @return 收起捨棄確認、保留輸入的表單
 */
internal fun PaymentMethodManagementForm.keepingInput(): PaymentMethodManagementForm = when (this) {
    is PaymentMethodManagementForm.Add ->
        PaymentMethodManagementForm.Add(form.copy(isDiscardConfirmationPresented = false))
    is PaymentMethodManagementForm.Edit -> withEdit { it.copy(isDiscardConfirmationPresented = false) }
}

/**
 * 寫入或重新讀取沒有完成，保留輸入
 *
 * @param problem 沒有完成的原因
 * @return 顯示原因、不在存檔中的表單
 */
internal fun PaymentMethodManagementForm.failed(problem: LookupFormProblem): PaymentMethodManagementForm =
    when (this) {
        is PaymentMethodManagementForm.Add -> PaymentMethodManagementForm.Add(form.failed(problem))
        is PaymentMethodManagementForm.Edit -> withEdit { it.copy(isSaving = false, problem = problem) }
    }
