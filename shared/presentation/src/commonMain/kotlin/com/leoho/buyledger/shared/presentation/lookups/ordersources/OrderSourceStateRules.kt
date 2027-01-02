package com.leoho.buyledger.shared.presentation.lookups.ordersources

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.lookups.LookupNotice
import com.leoho.buyledger.shared.presentation.lookups.firstNamed

// 訂單來源管理畫面只改狀態的規則

/** 編輯表單需要的主檔種類，任一種讀取失敗就不能開啟或重新載入 */
internal val editFormCatalogKinds =
    listOf(LookupCatalogKind.ORDER_SOURCE, LookupCatalogKind.FEE_ITEM, LookupCatalogKind.PAYMENT_METHOD)

/** 是否可以開啟表單或刪除確認：畫面上還沒有其中任何一個 */
internal val OrderSourceManagementState.canPresent: Boolean
    get() = form == null && deletionCandidate == null

/** 開啟中的表單是否正在存檔 */
internal val OrderSourceManagementForm.isSaving: Boolean
    get() = when (this) {
        is OrderSourceManagementForm.Add -> form.isSaving
        is OrderSourceManagementForm.Edit -> form.isSaving
    }

/** 表單能不能載入最新內容 */
internal val OrderSourceEditForm.isReloadable: Boolean
    get() = problem == LookupFormProblem.CHANGED_ELSEWHERE || problem == LookupFormProblem.RELOAD_FAILED

/**
 * 套用訂閱讀到的主檔，開啟中的編輯表單也換成最新的名稱；訂單來源讀取失敗時保留已顯示的內容
 *
 * @param result 讀到的主檔與讀取失敗的種類
 * @return 新的狀態
 */
internal fun OrderSourceManagementState.receiving(result: LookupCatalogReadResult): OrderSourceManagementState {
    if (LookupCatalogKind.ORDER_SOURCE in result.failures) return receivingFailure()
    val names = result.catalog.orderSourceNames
    return copy(content = OrderSourceManagementContent.Loaded(names, isRefreshFailed = false))
        .updatingEditForm { copy(draft = draft.copy(orderSourceNames = names)) }
}

/**
 * 讀取失敗
 *
 * @return 清單已經有內容時保留並標示失敗，否則是載入失敗
 */
internal fun OrderSourceManagementState.receivingFailure(): OrderSourceManagementState {
    val current = content
    return copy(
        content = if (current is OrderSourceManagementContent.Loaded) {
            current.copy(isRefreshFailed = true)
        } else {
            OrderSourceManagementContent.Failed
        },
    )
}

/**
 * 以讀到的主檔開啟編輯表單
 *
 * @param name 要編輯的訂單來源名稱
 * @param result 讀到的主檔與讀取失敗的種類
 * @param collator 名稱的排序規則
 * @return 開啟表單的狀態；讀不到或項目已經不在時改顯示通知；已經有表單或刪除確認時不變
 */
internal fun OrderSourceManagementState.opening(
    name: String,
    result: LookupCatalogReadResult,
    collator: NameCollator,
): OrderSourceManagementState {
    if (!canPresent) return this
    if (editFormCatalogKinds.any { it in result.failures }) return noticing(LookupNotice.OPEN_FAILED)
    val base = result.catalog.orderSourceInfos.firstNamed(name) { it.name }
        ?: return noticing(LookupNotice.REMOVED_ELSEWHERE)
    return copy(form = OrderSourceManagementForm.Edit(editingOrderSourceForm(base, result.catalog, collator)))
}

/**
 * 以最新內容取代表單的基底與輸入
 *
 * @param editedName 表單編輯前的名稱
 * @param result 讀到的主檔與讀取失敗的種類
 * @param collator 名稱的排序規則
 * @return 讀取失敗時保留輸入，項目已經不在時只能關閉
 */
internal fun OrderSourceManagementState.replacingBase(
    editedName: String,
    result: LookupCatalogReadResult,
    collator: NameCollator,
): OrderSourceManagementState = updatingEditForm {
    if (!isReloadable || originalName != editedName) return@updatingEditForm this
    if (editFormCatalogKinds.any { it in result.failures }) {
        return@updatingEditForm copy(problem = LookupFormProblem.RELOAD_FAILED)
    }
    val base = result.catalog.orderSourceInfos.firstNamed(editedName) { it.name }
        ?: return@updatingEditForm copy(problem = LookupFormProblem.REMOVED_ELSEWHERE)
    editingOrderSourceForm(base, result.catalog, collator)
}

/**
 * 套用輸入的名稱
 *
 * @param text 輸入欄目前的文字
 * @param collator 名稱的排序規則
 * @return 沒有表單或存檔途中時不變
 */
internal fun OrderSourceManagementState.typingName(text: String, collator: NameCollator): OrderSourceManagementState =
    when (val current = form) {
        is OrderSourceManagementForm.Add -> if (current.form.isSaving) {
            this
        } else {
            copy(form = OrderSourceManagementForm.Add(current.form.copy(name = text)))
        }

        is OrderSourceManagementForm.Edit -> editingDraft(collator) { copy(name = text) }

        null -> this
    }

/**
 * 修改編輯表單的輸入、重算顯示內容並清掉上次的拒絕原因
 *
 * @param collator 名稱的排序規則
 * @param change 由目前的輸入算出新的輸入
 * @return 沒有編輯表單或存檔途中時不變
 */
internal fun OrderSourceManagementState.editingDraft(
    collator: NameCollator,
    change: OrderSourceDraft.() -> OrderSourceDraft,
): OrderSourceManagementState = updatingEditForm {
    if (isSaving) this else withDraft(draft.change(), collator).copy(rejection = null)
}

/**
 * 套用輸入的費用數值
 *
 * @param text 輸入的十進位字串
 * @param collator 名稱的排序規則
 * @param change 由輸入與數值算出新的輸入
 * @return 讀不懂時不變
 */
internal fun OrderSourceManagementState.typingNumber(
    text: String,
    collator: NameCollator,
    change: OrderSourceDraft.(BigDecimal) -> OrderSourceDraft,
): OrderSourceManagementState {
    val parsed = CanonicalDecimal.parse(text) ?: return this
    return editingDraft(collator) { change(parsed) }
}

/**
 * 修改開啟中的編輯表單
 *
 * @param change 表單的修改
 * @return 開啟的不是編輯表單時不變
 */
internal fun OrderSourceManagementState.updatingEditForm(
    change: OrderSourceEditForm.() -> OrderSourceEditForm,
): OrderSourceManagementState {
    val current = form as? OrderSourceManagementForm.Edit ?: return this
    return copy(form = OrderSourceManagementForm.Edit(current.form.change()))
}

/**
 * 套用編輯表單的寫入結果
 *
 * @param change 寫入結束後的表單
 * @return 沒有正在存檔的編輯表單時不變
 */
internal fun OrderSourceManagementState.finishingSave(
    change: OrderSourceEditForm.() -> OrderSourceEditForm,
): OrderSourceManagementState = updatingEditForm { if (isSaving) change() else this }

/**
 * 寫入沒有完成，保留輸入並顯示原因
 *
 * @param problem 沒有完成的原因
 * @return 沒有正在存檔的表單時不變
 */
internal fun OrderSourceManagementState.failingSave(problem: LookupFormProblem): OrderSourceManagementState =
    when (val current = form) {
        is OrderSourceManagementForm.Add ->
            if (current.form.isSaving) {
                copy(form = OrderSourceManagementForm.Add(current.form.failed(problem)))
            } else {
                this
            }

        is OrderSourceManagementForm.Edit -> finishingSave { copy(isSaving = false, problem = problem) }

        null -> this
    }

/**
 * 使用者選擇繼續編輯
 *
 * @return 收起捨棄確認的狀態
 */
internal fun OrderSourceManagementState.keepingEditing(): OrderSourceManagementState = when (val current = form) {
    is OrderSourceManagementForm.Add ->
        copy(form = OrderSourceManagementForm.Add(current.form.copy(isDiscardConfirmationPresented = false)))

    is OrderSourceManagementForm.Edit -> updatingEditForm { copy(isDiscardConfirmationPresented = false) }

    null -> this
}

/**
 * 加上一則失敗通知；已經有通知時保留原本的
 *
 * @param notice 要告知的失敗
 * @return 有通知的狀態
 */
internal fun OrderSourceManagementState.noticing(notice: LookupNotice): OrderSourceManagementState =
    copy(notice = this.notice ?: notice)
