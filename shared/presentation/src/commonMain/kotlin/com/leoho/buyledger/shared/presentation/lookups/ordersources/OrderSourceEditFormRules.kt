package com.leoho.buyledger.shared.presentation.lookups.ordersources

import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.domain.OrderSourceConfigurationViolation
import com.leoho.buyledger.shared.domain.OrderSourceRejection
import com.leoho.buyledger.shared.domain.violation

// 訂單來源表單顯示的內容與送出前的預檢

/** 按下儲存後要做的事 */
internal sealed interface OrderSourceSubmission {

    /**
     * 留在表單並顯示原因
     *
     * @property rejection 擋下的原因
     */
    data class Reject(val rejection: OrderSourceFormRejection) : OrderSourceSubmission

    /** 新名稱已被另一個訂單來源使用，先詢問使用者要不要合併 */
    data object ConfirmMerge : OrderSourceSubmission

    /**
     * 更新訂單來源，沒有撞名
     *
     * @property base 開啟表單時的訂單來源
     * @property edited 更新後的內容
     */
    data class Update(val base: OrderSourceInfo, val edited: OrderSourceInfo) : OrderSourceSubmission
}

/**
 * 剛開啟的編輯表單
 *
 * @param base 要編輯的訂單來源
 * @param catalog 和 [base] 同一次讀到的主檔
 * @param collator 名稱的排序規則
 * @return 內容和 [base] 相同、沒有任何原因與確認的表單
 */
internal fun editingOrderSourceForm(
    base: OrderSourceInfo,
    catalog: LookupCatalog,
    collator: NameCollator,
): OrderSourceEditForm {
    val draft = draftOf(base, catalog)
    val blank = OrderSourceEditForm(
        originalName = base.name,
        name = base.name,
        fees = emptyList(),
        canAddFee = false,
        acceptedPaymentMethods = emptyList(),
        canAddAcceptedPaymentMethod = false,
        isSaving = false,
        isDiscardConfirmationPresented = false,
        isMergeConfirmationPresented = false,
        rejection = null,
        problem = null,
        hasUnsavedChanges = false,
        draft = draft,
    )
    return blank.withDraft(draft, collator)
}

/**
 * 換上新的輸入，重算畫面顯示的列與是否有未儲存的變更
 *
 * @param draft 新的輸入
 * @param collator 名稱的排序規則
 * @return 狀態欄位不變的表單
 */
internal fun OrderSourceEditForm.withDraft(draft: OrderSourceDraft, collator: NameCollator): OrderSourceEditForm =
    copy(
        name = draft.name,
        fees = draft.fees.map { draft.row(it, draft.feeOptions(collator, it.feeItemName)) },
        canAddFee = draft.feeOptions(collator, current = null).isNotEmpty(),
        acceptedPaymentMethods = draft.acceptedPaymentMethods.map { draft.paymentRow(it, collator) },
        canAddAcceptedPaymentMethod = draft.paymentMethodOptions(collator, current = null).isNotEmpty(),
        hasUnsavedChanges = draft.candidate() != draft.base,
        draft = draft,
    )

/**
 * 送出前的預檢：依序檢查名稱、設定與撞名
 *
 * @return 按下儲存後要做的事
 */
internal fun OrderSourceDraft.submission(): OrderSourceSubmission {
    val candidate = candidate()
    if (candidate.name.isEmpty()) return OrderSourceSubmission.Reject(OrderSourceFormRejection.EmptyName)
    candidate.violation(catalog.feeItems, catalog.paymentMethods)?.let {
        return OrderSourceSubmission.Reject(it.toFormRejection())
    }
    val key = nameKey(candidate.name)
    val isCollision = key != nameKey(base.name) && orderSourceNames.any { nameKey(it) == key }
    return if (isCollision) OrderSourceSubmission.ConfirmMerge else OrderSourceSubmission.Update(base, candidate)
}

/**
 * 寫入時被拒絕的原因換成表單顯示的原因
 *
 * @return 表單的原因
 */
internal fun OrderSourceRejection.toFormRejection(): OrderSourceFormRejection = when (this) {
    OrderSourceRejection.EmptyName -> OrderSourceFormRejection.EmptyName
    is OrderSourceRejection.InvalidConfiguration -> violation.toFormRejection()
    OrderSourceRejection.NameAlreadyUsed -> OrderSourceFormRejection.NameAlreadyUsed
}

/**
 * 不合法的設定換成表單顯示的原因
 *
 * @return 表單的原因
 */
private fun OrderSourceConfigurationViolation.toFormRejection(): OrderSourceFormRejection = when (this) {
    is OrderSourceConfigurationViolation.FeeItemOnSourceAndPaymentMethod ->
        OrderSourceFormRejection.FeeItemOnSourceAndPaymentMethod(feeItemName)
    is OrderSourceConfigurationViolation.DuplicateFeeItem -> OrderSourceFormRejection.DuplicateFeeItem(feeItemName)
    is OrderSourceConfigurationViolation.DuplicateAcceptedPaymentMethod ->
        OrderSourceFormRejection.DuplicateAcceptedPaymentMethod(paymentMethodName)
    is OrderSourceConfigurationViolation.UnknownFeeItem -> OrderSourceFormRejection.UnknownFeeItem(feeItemName)
    is OrderSourceConfigurationViolation.UnknownPaymentMethod ->
        OrderSourceFormRejection.UnknownPaymentMethod(paymentMethodName)
    is OrderSourceConfigurationViolation.InvalidValue -> OrderSourceFormRejection.InvalidFeeValue(feeItemName)
}

/**
 * 表單上的一列費用
 *
 * @param fee 費用的輸入
 * @param options 可以改選的費用項目名稱
 * @return 畫面顯示的列
 */
private fun OrderSourceDraft.row(fee: FeeDraft, options: List<String>): OrderSourceFeeRow = OrderSourceFeeRow(
    feeItemName = fee.feeItemName,
    calculation = catalog.calculationOf(fee.feeItemName),
    value = CanonicalDecimal.format(fee.input),
    options = options,
)

/**
 * 表單上的一個接受的付款方式
 *
 * @param method 付款方式的輸入
 * @param collator 名稱的排序規則
 * @return 畫面顯示的付款方式與費用
 */
private fun OrderSourceDraft.paymentRow(
    method: PaymentMethodDraft,
    collator: NameCollator,
): OrderSourcePaymentRow = OrderSourcePaymentRow(
    paymentMethodName = method.paymentMethodName,
    options = paymentMethodOptions(collator, method.paymentMethodName),
    fees = method.fees.map { row(it, paymentFeeOptions(collator, method.paymentMethodName, it.feeItemName)) },
    canAddFee = paymentFeeOptions(collator, method.paymentMethodName, current = null).isNotEmpty(),
)
