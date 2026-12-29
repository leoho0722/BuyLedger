package com.leoho.buyledger.shared.presentation.lookups.paymentmethods

import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.lookups.LookupNotice

/** 是否可以開啟表單或刪除確認：畫面上還沒有其中任何一個 */
internal val PaymentMethodManagementState.canPresent: Boolean
    get() = form == null && deletionCandidate == null

/**
 * 等待確認回溯更正時，不處理修改欄位、送出與關閉表單的意圖
 *
 * @param intent 要處理的意圖
 * @return 是否忽略
 */
internal fun PaymentMethodManagementState.ignores(intent: PaymentMethodManagementIntent): Boolean =
    (form as? PaymentMethodManagementForm.Edit)?.form?.correction != null && when (intent) {
        is PaymentMethodManagementIntent.NameChanged,
        is PaymentMethodManagementIntent.CardlessChanged,
        is PaymentMethodManagementIntent.BankTransferChanged,
        PaymentMethodManagementIntent.SaveTapped,
        PaymentMethodManagementIntent.CancelTapped,
        PaymentMethodManagementIntent.DiscardConfirmed,
        -> true

        else -> false
    }

/**
 * 加上失敗通知；已經有通知時保留原本的
 *
 * @param notice 新的通知
 * @return 有通知的狀態
 */
internal fun PaymentMethodManagementState.noticing(notice: LookupNotice): PaymentMethodManagementState =
    copy(notice = this.notice ?: notice)

/**
 * 讀到主檔
 *
 * @param result 讀到的主檔
 * @return 付款方式讀取成功時清單換成讀到的項目，失敗時同 [receivingFailure]
 */
internal fun PaymentMethodManagementState.receiving(result: LookupCatalogReadResult): PaymentMethodManagementState =
    if (LookupCatalogKind.PAYMENT_METHOD in result.failures) {
        receivingFailure()
    } else {
        val items = result.catalog.paymentMethodRows()
        copy(content = PaymentMethodManagementContent.Loaded(items, isRefreshFailed = false))
    }

/**
 * 讀取失敗
 *
 * @return 清單已經有內容時保留並標示失敗，否則是載入失敗
 */
internal fun PaymentMethodManagementState.receivingFailure(): PaymentMethodManagementState {
    val current = content
    return copy(
        content = if (current is PaymentMethodManagementContent.Loaded) {
            current.copy(isRefreshFailed = true)
        } else {
            PaymentMethodManagementContent.Failed
        },
    )
}

/**
 * 以讀到的主檔開啟編輯表單
 *
 * @param name 要編輯的付款方式
 * @param result 讀到的主檔
 * @return 有編輯表單的狀態；讀不到或項目不在時是通知；已經有表單或刪除確認時不變
 */
internal fun PaymentMethodManagementState.openingEditForm(
    name: String,
    result: LookupCatalogReadResult,
): PaymentMethodManagementState {
    if (!canPresent) return this
    if (LookupCatalogKind.PAYMENT_METHOD in result.failures) {
        return noticing(LookupNotice.OPEN_FAILED)
    }
    val base = result.catalog.editablePaymentMethod(name)
        ?: return noticing(LookupNotice.REMOVED_ELSEWHERE)
    return copy(form = PaymentMethodManagementForm.Edit(editForm(base)))
}

/**
 * 內容已經過期、可以載入最新內容的編輯表單
 *
 * @return 因衝突或重新讀取失敗而不能送出的表單；沒有時是 `null`
 */
internal fun PaymentMethodManagementState.outdatedForm(): PaymentMethodEditForm? =
    (form as? PaymentMethodManagementForm.Edit)?.form?.takeIf {
        it.problem == LookupFormProblem.CHANGED_ELSEWHERE || it.problem == LookupFormProblem.RELOAD_FAILED
    }

/**
 * 以最新的主檔取代編輯表單的基底與輸入
 *
 * @param name 要求載入時表單編輯前的名稱
 * @param result 讀到的主檔
 * @return 換成最新內容的表單；讀不到或項目不在時保留輸入並顯示原因；表單不需要載入時不變
 */
internal fun PaymentMethodManagementState.applyingLatest(
    name: String,
    result: LookupCatalogReadResult,
): PaymentMethodManagementState {
    if (outdatedForm()?.originalName != name) return this
    if (LookupCatalogKind.PAYMENT_METHOD in result.failures) {
        return copy(form = form?.failed(LookupFormProblem.RELOAD_FAILED))
    }
    val base = result.catalog.editablePaymentMethod(name)
        ?: return copy(form = form?.failed(LookupFormProblem.REMOVED_ELSEWHERE))
    return copy(form = PaymentMethodManagementForm.Edit(editForm(base)))
}

/**
 * 讀不到最新的主檔，保留輸入並顯示原因
 *
 * @param name 要求載入時表單編輯前的名稱
 * @return 可以再載入一次的狀態；開啟的不是這個付款方式的編輯表單時不變
 */
internal fun PaymentMethodManagementState.failingLatest(name: String): PaymentMethodManagementState = copy(
    form = form?.withEdit {
        if (it.originalName == name) it.copy(isSaving = false, problem = LookupFormProblem.RELOAD_FAILED) else it
    },
)

/**
 * 送出的編輯要先確認：表單停止存檔並保留輸入
 *
 * @param affectedOrderCount 要重新計算的訂單筆數
 * @return 等待確認的狀態；沒有編輯表單時不變
 */
internal fun PaymentMethodManagementState.requiringConfirmation(
    affectedOrderCount: Int,
): PaymentMethodManagementState {
    val submitted = (form as? PaymentMethodManagementForm.Edit)?.form ?: return this
    val confirming = submitted.copy(isSaving = false, correction = PaymentMethodCorrection(affectedOrderCount))
    return copy(form = PaymentMethodManagementForm.Edit(confirming))
}
