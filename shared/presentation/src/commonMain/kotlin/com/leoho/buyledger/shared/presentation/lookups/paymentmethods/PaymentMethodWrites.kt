package com.leoho.buyledger.shared.presentation.lookups.paymentmethods

import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.data.PaymentMethodEditResult
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.faultCode
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem

/**
 * 新增付款方式的寫入
 *
 * @param addition 要新增的內容
 * @return 寫入的副作用
 */
internal fun LookupEdits.additionCommit(addition: LookupItemAddition): Effect<PaymentMethodManagementIntent> =
    Effect.Commit<PaymentMethodManagementIntent>(
        key = PaymentMethodManagementEffectKey.ADD_ITEM,
        failureIntent = SaveFailed(LookupFormProblem.SAVE_FAILED),
    ) {
        when (val result = addItem(LookupKind.PAYMENT_METHOD, addition)) {
            is PersistenceResult.Success -> CommitResult.Completed(SaveSucceeded)
            is PersistenceResult.Failure ->
                CommitResult.Failed(SaveFailed(LookupFormProblem.SAVE_FAILED), result.failure.faultCode)
        }
    }

/**
 * 刪除付款方式的寫入
 *
 * @param name 要刪除的名稱
 * @return 寫入的副作用
 */
internal fun LookupEdits.removalCommit(name: String): Effect<PaymentMethodManagementIntent> =
    Effect.Commit<PaymentMethodManagementIntent>(
        key = PaymentMethodManagementEffectKey.DELETE_ITEM,
        failureIntent = DeleteFailed,
    ) {
        when (val result = removeItem(LookupKind.PAYMENT_METHOD, name)) {
            is PersistenceResult.Success -> CommitResult.Completed(DeleteSucceeded)
            is PersistenceResult.Failure -> CommitResult.Failed(DeleteFailed, result.failure.faultCode)
        }
    }

/**
 * 送出的編輯：分類沒有改變或沒有訂單使用時直接寫入，否則不寫入、要求確認
 *
 * 筆數在寫入的副作用內讀取，不需確認的寫入在 Store 關閉後仍會完成
 *
 * @param form 送出的編輯表單
 * @return 寫入的副作用
 */
internal fun LookupEdits.editSubmissionCommit(form: PaymentMethodEditForm): Effect<PaymentMethodManagementIntent> =
    Effect.Commit<PaymentMethodManagementIntent>(
        key = PaymentMethodManagementEffectKey.EDIT_ITEM,
        failureIntent = SaveFailed(LookupFormProblem.SAVE_FAILED),
    ) {
        val isReclassified = form.base.flags != form.flags
        val count = if (isReclassified) countOrders(form.base.name) else PersistenceResult.Success(0)
        when (count) {
            is PersistenceResult.Failure ->
                CommitResult.Failed(SaveFailed(LookupFormProblem.SAVE_FAILED), count.failure.faultCode)
            is PersistenceResult.Success -> if (count.value > 0) {
                CommitResult.Failed(CorrectionRequired(count.value), "PaymentMethodCorrectionUnconfirmed")
            } else {
                writeEdit(form)
            }
        }
    }

/**
 * 使用者確認回溯更正後的寫入，不再查筆數
 *
 * @param form 開啟中的編輯表單
 * @return 寫入的副作用
 */
internal fun LookupEdits.confirmedEditCommit(form: PaymentMethodEditForm): Effect<PaymentMethodManagementIntent> =
    Effect.Commit<PaymentMethodManagementIntent>(
        key = PaymentMethodManagementEffectKey.EDIT_ITEM,
        failureIntent = SaveFailed(LookupFormProblem.SAVE_FAILED),
    ) { writeEdit(form) }

/**
 * 寫入付款方式與受影響的訂單
 *
 * @param form 送出的編輯表單
 * @return 寫入的結果；失敗與衝突帶有表單要顯示的原因
 */
private suspend fun LookupEdits.writeEdit(
    form: PaymentMethodEditForm,
): CommitResult<PaymentMethodManagementIntent> {
    val newName = form.name.trimmedWhitespace()
    return when (val result = applyPaymentMethodEdit(form.base, newName, form.flags)) {
        is PersistenceResult.Failure ->
            CommitResult.Failed(SaveFailed(LookupFormProblem.SAVE_FAILED), result.failure.faultCode)
        is PersistenceResult.Success -> {
            val conflict = result.value as? PaymentMethodEditResult.Conflict
            if (conflict == null) {
                CommitResult.Completed(SaveSucceeded)
            } else {
                val problem = if (conflict.current == null) {
                    LookupFormProblem.REMOVED_ELSEWHERE
                } else {
                    LookupFormProblem.CHANGED_ELSEWHERE
                }
                CommitResult.Failed(SaveFailed(problem), "PaymentMethodEditConflict")
            }
        }
    }
}
