package com.leoho.buyledger.shared.presentation.lookups.paymentmethods

import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.lookups.LookupNotice
import com.leoho.buyledger.shared.presentation.lookups.emptyLookupAddForm
import com.leoho.buyledger.shared.presentation.lookups.fetchCurrentCatalog
import com.leoho.buyledger.shared.presentation.observeLookupCatalog
import com.leoho.buyledger.shared.presentation.reloadLedger

/** 付款方式管理畫面副作用的鍵 */
internal enum class PaymentMethodManagementEffectKey : EffectKey {

    /** 訂閱主檔的查詢，直到 Store 關閉 */
    OBSERVE_CATALOG,

    /** 要求查詢重新讀取 */
    RELOAD_CATALOG,

    /** 為編輯表單讀取目前的主檔；新的讀取取消上一次 */
    LOAD_FORM,

    /** 新增付款方式 */
    ADD_ITEM,

    /** 寫入編輯與回溯更正 */
    EDIT_ITEM,

    /** 刪除付款方式 */
    DELETE_ITEM,
}

/**
 * 付款方式管理畫面的邏輯：訂閱主檔，新增、編輯與刪除付款方式
 *
 * 編輯改變分類而且有訂單使用時，先在表單上要求使用者確認，確認後才寫入；寫入會一併重新計算那些訂單
 *
 * @property lookups 全部主檔的查詢
 * @property edits 主檔的讀寫
 */
internal class PaymentMethodManagementReducer(
    private val lookups: LedgerQuerySource<LookupCatalogReadResult>,
    private val edits: LookupEdits,
) : Reducer<PaymentMethodManagementState, PaymentMethodManagementIntent, PaymentMethodManagementOutput> {

    /**
     * 還沒有讀到主檔的狀態
     *
     * @return 載入中，沒有表單、確認與通知
     */
    override fun initialState(): PaymentMethodManagementState = PaymentMethodManagementState(
        content = PaymentMethodManagementContent.Loading,
        form = null,
        deletionCandidate = null,
        notice = null,
    )

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態與要啟動的副作用
     */
    override fun reduce(
        state: PaymentMethodManagementState,
        intent: PaymentMethodManagementIntent,
    ): Next<PaymentMethodManagementState, PaymentMethodManagementIntent, PaymentMethodManagementOutput> {
        if (state.ignores(intent)) return Next(state)
        return when (intent) {
            Started -> Next(state, effects = listOf(observeCatalog()))

            is CatalogReceived -> Next(state.receiving(intent.result))

            CatalogLoadFailed -> Next(state.receivingFailure())

            PaymentMethodManagementIntent.RetryRequested -> retry(state)

            PaymentMethodManagementIntent.AddTapped -> add(state)

            is PaymentMethodManagementIntent.EditTapped -> requestEdit(state, intent.name)

            is EditCatalogReceived -> Next(state.openingEditForm(intent.name, intent.result))

            EditLoadFailed -> Next(if (state.canPresent) state.noticing(LookupNotice.OPEN_FAILED) else state)

            is PaymentMethodManagementIntent.NameChanged ->
                Next(state.copy(form = state.form?.withName(intent.name)))

            is PaymentMethodManagementIntent.CardlessChanged ->
                Next(state.copy(form = state.form?.withCardless(intent.isOn)))

            is PaymentMethodManagementIntent.BankTransferChanged ->
                Next(state.copy(form = state.form?.withBankTransfer(intent.isOn)))

            PaymentMethodManagementIntent.SaveTapped -> save(state)

            PaymentMethodManagementIntent.CancelTapped -> closeForm(state, state.form?.closing())

            PaymentMethodManagementIntent.DiscardConfirmed ->
                if (state.form?.isConfirmingDiscard == true) closeForm(state, form = null) else Next(state)

            PaymentMethodManagementIntent.DiscardCancelled -> Next(state.copy(form = state.form?.keepingInput()))

            PaymentMethodManagementIntent.LoadLatestTapped -> requestLatest(state)

            is LatestCatalogReceived -> Next(state.applyingLatest(intent.name, intent.result))

            is LatestLoadFailed -> Next(state.failingLatest(intent.name))

            SaveSucceeded -> Next(state.copy(form = null))

            is SaveFailed -> Next(state.copy(form = state.form?.failed(intent.problem)))

            is CorrectionRequired -> Next(state.requiringConfirmation(intent.affectedOrderCount))

            PaymentMethodManagementIntent.CorrectionConfirmed -> confirmCorrection(state)

            PaymentMethodManagementIntent.CorrectionCancelled ->
                Next(state.copy(form = state.form?.withEdit { it.copy(correction = null) }))

            is PaymentMethodManagementIntent.DeleteTapped -> requestDeletion(state, intent.name)

            PaymentMethodManagementIntent.DeleteConfirmed -> delete(state)

            PaymentMethodManagementIntent.DeleteCancelled -> Next(state.copy(deletionCandidate = null))

            DeleteSucceeded -> Next(state)

            DeleteFailed -> Next(state.noticing(LookupNotice.DELETE_FAILED))

            PaymentMethodManagementIntent.NoticeDismissed -> Next(state.copy(notice = null))
        }
    }

    /**
     * 訂閱主檔的查詢，每次讀取的結果回報成一個意圖
     *
     * @return 訂閱的副作用
     */
    private fun observeCatalog(): Effect<PaymentMethodManagementIntent> =
        observeLookupCatalog<PaymentMethodManagementIntent>(
            key = PaymentMethodManagementEffectKey.OBSERVE_CATALOG,
            source = lookups,
            kinds = listOf(LookupCatalogKind.PAYMENT_METHOD),
            loadFailed = CatalogLoadFailed,
            received = ::CatalogReceived,
        )

    /**
     * 要求重新讀取主檔；失敗的訊息留到讀取成功
     *
     * @param state 目前的狀態
     * @return 狀態不變，並要求查詢重新讀取
     */
    private fun retry(state: PaymentMethodManagementState): Step {
        val reload = reloadLedger<PaymentMethodManagementIntent>(
            PaymentMethodManagementEffectKey.RELOAD_CATALOG,
            listOf(lookups),
            CatalogLoadFailed,
        )
        return Next(state, effects = listOf(reload))
    }

    /**
     * 開啟新增表單，並取消還沒完成的編輯表單讀取
     *
     * @param state 目前的狀態
     * @return 有新增表單的狀態；已經有表單或刪除確認時不變
     */
    private fun add(state: PaymentMethodManagementState): Step {
        if (!state.canPresent) return Next(state)
        val form = PaymentMethodManagementForm.Add(emptyLookupAddForm(hasClassification = true))
        return Next(state.copy(form = form), effects = listOf(cancelFormLoading()))
    }

    /**
     * 讀取目前的主檔當編輯表單的基底；再點另一個項目時取消上一次讀取
     *
     * @param state 目前的狀態
     * @param name 要編輯的付款方式
     * @return 啟動讀取；已經有表單或刪除確認時不變
     */
    private fun requestEdit(state: PaymentMethodManagementState, name: String): Step {
        if (!state.canPresent) return Next(state)
        val load = Effect.Run<PaymentMethodManagementIntent>(
            key = PaymentMethodManagementEffectKey.LOAD_FORM,
            cancelInFlight = true,
            failureIntent = EditLoadFailed,
        ) {
            emit(EditCatalogReceived(name, fetchCurrentCatalog(edits, listOf(LookupCatalogKind.PAYMENT_METHOD))))
        }
        return Next(state, effects = listOf(load))
    }

    /**
     * 衝突後重新讀取主檔
     *
     * @param state 目前的狀態
     * @return 清掉上一次載入失敗的原因並啟動讀取；表單不需要載入最新內容時不變
     */
    private fun requestLatest(state: PaymentMethodManagementState): Step {
        val name = state.outdatedForm()?.originalName ?: return Next(state)
        val load = Effect.Run<PaymentMethodManagementIntent>(
            key = PaymentMethodManagementEffectKey.LOAD_FORM,
            cancelInFlight = true,
            failureIntent = LatestLoadFailed(name),
        ) {
            emit(LatestCatalogReceived(name, fetchCurrentCatalog(edits, listOf(LookupCatalogKind.PAYMENT_METHOD))))
        }
        val reloading = state.form?.failed(LookupFormProblem.CHANGED_ELSEWHERE)
        return Next(state.copy(form = reloading), effects = listOf(load))
    }

    /**
     * 送出開啟中的表單；不能送出時不變，存檔途中的第二次送出因此不會寫入
     *
     * @param state 目前的狀態
     * @return 表單改成存檔中，並啟動對應的寫入
     */
    private fun save(state: PaymentMethodManagementState): Step = when (val form = state.form) {
        is PaymentMethodManagementForm.Add -> if (form.form.canSubmit) {
            Next(
                state.copy(form = PaymentMethodManagementForm.Add(form.form.saving())),
                effects = listOf(edits.additionCommit(form.form.addition)),
            )
        } else {
            Next(state)
        }

        is PaymentMethodManagementForm.Edit -> if (form.form.canSubmit) {
            val saving = form.form.copy(isSaving = true, isDiscardConfirmationPresented = false, problem = null)
            Next(
                state.copy(form = PaymentMethodManagementForm.Edit(saving)),
                effects = listOf(edits.editSubmissionCommit(form.form)),
            )
        } else {
            Next(state)
        }

        null -> Next(state)
    }

    /**
     * 使用者要求關閉表單後的狀態
     *
     * @param state 目前的狀態
     * @param form 要留下的表單；`null` 代表關閉
     * @return 關閉時一併取消還沒完成的讀取
     */
    private fun closeForm(state: PaymentMethodManagementState, form: PaymentMethodManagementForm?): Step = Next(
        state.copy(form = form),
        effects = if (form == null) listOf(cancelFormLoading()) else emptyList(),
    )

    /**
     * 取消還沒完成的編輯表單讀取
     *
     * @return 取消的副作用
     */
    private fun cancelFormLoading(): Effect<PaymentMethodManagementIntent> =
        Effect.Cancel(PaymentMethodManagementEffectKey.LOAD_FORM)

    /**
     * 寫入使用者確認的回溯更正
     *
     * @param state 目前的狀態
     * @return 收起確認、表單改成存檔中並啟動寫入；沒有等待確認的更正時不變
     */
    private fun confirmCorrection(state: PaymentMethodManagementState): Step {
        val form = (state.form as? PaymentMethodManagementForm.Edit)
            ?.form
            ?.takeIf { it.correction != null } ?: return Next(state)
        val saving = form.copy(isSaving = true, isDiscardConfirmationPresented = false, correction = null)
        return Next(
            state.copy(form = PaymentMethodManagementForm.Edit(saving)),
            effects = listOf(edits.confirmedEditCommit(form)),
        )
    }

    /**
     * 要求刪除，並取消還沒完成的編輯表單讀取
     *
     * @param state 目前的狀態
     * @param name 要刪除的付款方式
     * @return 等待確認刪除的狀態；已經有表單或刪除確認時不變
     */
    private fun requestDeletion(state: PaymentMethodManagementState, name: String): Step = if (state.canPresent) {
        Next(state.copy(deletionCandidate = name), effects = listOf(cancelFormLoading()))
    } else {
        Next(state)
    }

    /**
     * 刪除正在確認的付款方式
     *
     * @param state 目前的狀態
     * @return 關閉確認並啟動刪除；沒有正在確認的項目時不變
     */
    private fun delete(state: PaymentMethodManagementState): Step {
        val name = state.deletionCandidate ?: return Next(state)
        return Next(state.copy(deletionCandidate = null), effects = listOf(edits.removalCommit(name)))
    }
}

/** reducer 一次處理的結果 */
private typealias Step =
    Next<PaymentMethodManagementState, PaymentMethodManagementIntent, PaymentMethodManagementOutput>
