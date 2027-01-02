package com.leoho.buyledger.shared.presentation.lookups.ordersources

import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.data.OrderSourceWriteOutcome
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.faultCode
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.lookups.LookupNotice
import com.leoho.buyledger.shared.presentation.lookups.conflictProblem
import com.leoho.buyledger.shared.presentation.lookups.emptyLookupAddForm
import com.leoho.buyledger.shared.presentation.lookups.fetchCurrentCatalog
import com.leoho.buyledger.shared.presentation.observeLookupCatalog
import com.leoho.buyledger.shared.presentation.reloadLedger

/** 訂單來源管理畫面副作用的鍵 */
internal enum class OrderSourceEffectKey : EffectKey {

    /** 訂閱主檔的查詢，直到 Store 關閉 */
    OBSERVE_CATALOG,

    /** 要求查詢重新讀取 */
    RELOAD_CATALOG,

    /** 為開啟表單或載入最新內容讀取目前的主檔 */
    LOAD_FORM,

    /** 寫入表單的內容 */
    SAVE,

    /** 刪除訂單來源 */
    DELETE,
}

/** 寫入被業務規則拒絕時記進 log 的代碼 */
internal const val ORDER_SOURCE_REJECTED_CODE = "ORDER_SOURCE_REJECTED"

/** 寫入衝突時記進 log 的代碼 */
internal const val ORDER_SOURCE_CONFLICT_CODE = "ORDER_SOURCE_CONFLICT"

/**
 * 訂單來源管理畫面的邏輯：清單、新增與編輯表單、刪除確認與失敗通知
 *
 * 寫入成功後不自己更新清單，由主檔查詢的訂閱收到新內容
 *
 * @property lookups 全部主檔的查詢
 * @property edits 主檔的寫入與單次讀取
 * @property nameCollator 名稱的排序規則
 */
internal class OrderSourceManagementReducer(
    private val lookups: LedgerQuerySource<LookupCatalogReadResult>,
    private val edits: LookupEdits,
    private val nameCollator: NameCollator,
) : Reducer<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> {

    /**
     * 還沒讀到主檔的狀態
     *
     * @return 載入中，沒有表單、確認與通知
     */
    override fun initialState(): OrderSourceManagementState = OrderSourceManagementState(
        content = OrderSourceManagementContent.Loading,
        form = null,
        deletionCandidate = null,
        notice = null,
    )

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態與要啟動或取消的副作用
     */
    override fun reduce(
        state: OrderSourceManagementState,
        intent: OrderSourceManagementIntent,
    ): Next<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> = when (intent) {
        Started -> Next(state, effects = listOf(observeCatalog()))

        is CatalogReceived -> Next(state.receiving(intent.result))

        CatalogLoadFailed -> Next(state.receivingFailure())

        OrderSourceManagementIntent.RetryRequested -> Next(state, effects = listOf(reloadCatalog()))

        OrderSourceManagementIntent.AddTapped -> openAdding(state)

        is OrderSourceManagementIntent.EditTapped -> loadForEditing(state, intent.name)

        is EditCatalogReceived -> Next(state.opening(intent.name, intent.result, nameCollator))

        EditLoadFailed -> Next(if (state.canPresent) state.noticing(LookupNotice.OPEN_FAILED) else state)

        is OrderSourceManagementIntent.DeleteTapped -> requestDeletion(state, intent.name)

        OrderSourceManagementIntent.DeleteConfirmed -> delete(state)

        OrderSourceManagementIntent.DeleteCancelled -> Next(state.copy(deletionCandidate = null))

        DeleteSucceeded -> Next(state)

        DeleteFailed -> Next(state.noticing(LookupNotice.DELETE_FAILED))

        OrderSourceManagementIntent.NoticeDismissed -> Next(state.copy(notice = null))

        is OrderSourceManagementIntent.NameChanged -> Next(state.typingName(intent.name, nameCollator))

        OrderSourceManagementIntent.FeeAddTapped -> Next(state.editingDraft(nameCollator) { addingFee(nameCollator) })

        is OrderSourceManagementIntent.FeeRemoved ->
            Next(state.editingDraft(nameCollator) { removingFee(intent.feeItemName) })

        is OrderSourceManagementIntent.FeeItemSelected ->
            Next(state.editingDraft(nameCollator) { selectingFeeItem(intent.previous, intent.selected) })

        is OrderSourceManagementIntent.FeeValueChanged ->
            Next(state.typingNumber(intent.value, nameCollator) { typingFee(intent.feeItemName, it) })

        OrderSourceManagementIntent.PaymentMethodAddTapped ->
            Next(state.editingDraft(nameCollator) { addingPaymentMethod(nameCollator) })

        is OrderSourceManagementIntent.PaymentMethodRemoved ->
            Next(state.editingDraft(nameCollator) { removingPaymentMethod(intent.paymentMethodName) })

        is OrderSourceManagementIntent.PaymentMethodSelected ->
            Next(state.editingDraft(nameCollator) { selectingPaymentMethod(intent.previous, intent.selected) })

        is OrderSourceManagementIntent.PaymentFeeAddTapped ->
            Next(state.editingDraft(nameCollator) { addingPaymentFee(nameCollator, intent.paymentMethodName) })

        is OrderSourceManagementIntent.PaymentFeeRemoved ->
            Next(state.editingDraft(nameCollator) { removingPaymentFee(intent.paymentMethodName, intent.feeItemName) })

        is OrderSourceManagementIntent.PaymentFeeItemSelected -> Next(
            state.editingDraft(nameCollator) {
                selectingPaymentFeeItem(intent.paymentMethodName, intent.previous, intent.selected)
            },
        )

        is OrderSourceManagementIntent.PaymentFeeValueChanged -> Next(
            state.typingNumber(intent.value, nameCollator) {
                typingPaymentFee(intent.paymentMethodName, intent.feeItemName, it)
            },
        )

        OrderSourceManagementIntent.SaveTapped -> submit(state)

        OrderSourceManagementIntent.MergeConfirmed -> merge(state)

        OrderSourceManagementIntent.MergeCancelled ->
            Next(state.updatingEditForm { copy(isMergeConfirmationPresented = false) })

        OrderSourceManagementIntent.CancelTapped -> cancel(state)

        OrderSourceManagementIntent.DiscardConfirmed -> discard(state)

        OrderSourceManagementIntent.DiscardCancelled -> Next(state.keepingEditing())

        OrderSourceManagementIntent.LoadLatestTapped -> loadLatest(state)

        is LatestCatalogReceived -> Next(state.replacingBase(intent.name, intent.result, nameCollator))

        is LatestLoadFailed -> Next(
            state.updatingEditForm {
                if (originalName == intent.name) copy(problem = LookupFormProblem.RELOAD_FAILED) else this
            },
        )

        SaveSucceeded -> Next(if (state.form?.isSaving == true) state.copy(form = null) else state)

        is SaveFailed -> Next(state.failingSave(intent.problem))

        is SaveRejected ->
            Next(state.finishingSave { copy(isSaving = false, rejection = intent.rejection) })
    }

    /**
     * 訂閱主檔
     *
     * @return 訂閱的副作用
     */
    private fun observeCatalog(): Effect<OrderSourceManagementIntent> =
        observeLookupCatalog<OrderSourceManagementIntent>(
            key = OrderSourceEffectKey.OBSERVE_CATALOG,
            source = lookups,
            kinds = listOf(LookupCatalogKind.ORDER_SOURCE),
            loadFailed = CatalogLoadFailed,
            received = ::CatalogReceived,
        )

    /**
     * 要求主檔重新讀取
     *
     * @return 重新讀取的副作用
     */
    private fun reloadCatalog(): Effect<OrderSourceManagementIntent> = reloadLedger<OrderSourceManagementIntent>(
        key = OrderSourceEffectKey.RELOAD_CATALOG,
        sources = listOf(lookups),
        loadFailed = CatalogLoadFailed,
    )

    /**
     * 開啟新增表單，取消還在讀取的編輯表單
     *
     * @param state 目前的狀態
     * @return 已經有表單或刪除確認時不變
     */
    private fun openAdding(
        state: OrderSourceManagementState,
    ): Next<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> =
        if (state.canPresent) {
            val form = OrderSourceManagementForm.Add(emptyLookupAddForm(hasClassification = false))
            Next(state.copy(form = form), effects = listOf(Effect.Cancel(OrderSourceEffectKey.LOAD_FORM)))
        } else {
            Next(state)
        }

    /**
     * 讀取目前的主檔，讀到後才開啟編輯表單
     *
     * @param state 目前的狀態
     * @param name 要編輯的訂單來源名稱
     * @return 已經有表單或刪除確認時不讀取；否則取消前一次讀取並啟動新的
     */
    private fun loadForEditing(
        state: OrderSourceManagementState,
        name: String,
    ): Next<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> {
        if (!state.canPresent) return Next(state)
        val load = Effect.Run<OrderSourceManagementIntent>(
            key = OrderSourceEffectKey.LOAD_FORM,
            cancelInFlight = true,
            failureIntent = EditLoadFailed,
        ) {
            emit(EditCatalogReceived(name, fetchCurrentCatalog(edits, editFormCatalogKinds)))
        }
        return Next(state, effects = listOf(load))
    }

    /**
     * 開啟刪除確認，取消還在讀取的編輯表單
     *
     * @param state 目前的狀態
     * @param name 要刪除的訂單來源名稱
     * @return 已經有表單或刪除確認時不變
     */
    private fun requestDeletion(
        state: OrderSourceManagementState,
        name: String,
    ): Next<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> =
        if (state.canPresent) {
            Next(state.copy(deletionCandidate = name), effects = listOf(Effect.Cancel(OrderSourceEffectKey.LOAD_FORM)))
        } else {
            Next(state)
        }

    /**
     * 刪除確認中的訂單來源
     *
     * @param state 目前的狀態
     * @return 沒有要刪除的項目時不變
     */
    private fun delete(
        state: OrderSourceManagementState,
    ): Next<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> {
        val name = state.deletionCandidate ?: return Next(state)
        val write = Effect.Commit<OrderSourceManagementIntent>(
            key = OrderSourceEffectKey.DELETE,
            failureIntent = DeleteFailed,
        ) {
            when (val result = edits.removeItem(LookupKind.ORDER_SOURCE, name)) {
                is PersistenceResult.Success -> CommitResult.Completed(DeleteSucceeded)
                is PersistenceResult.Failure -> CommitResult.Failed(DeleteFailed, result.failure.faultCode)
            }
        }
        return Next(state.copy(deletionCandidate = null), effects = listOf(write))
    }

    /**
     * 按下新增或儲存：預檢通過就寫入
     *
     * @param state 目前的狀態
     * @return 不能送出時不變
     */
    private fun submit(
        state: OrderSourceManagementState,
    ): Next<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> =
        when (val form = state.form) {
            is OrderSourceManagementForm.Add -> submitAddition(state, form)
            is OrderSourceManagementForm.Edit -> submitEditing(state, form.form)
            null -> Next(state)
        }

    /**
     * 寫入新增的訂單來源
     *
     * @param state 目前的狀態
     * @param form 新增表單
     * @return 名稱是空的或正在存檔時不變
     */
    private fun submitAddition(
        state: OrderSourceManagementState,
        form: OrderSourceManagementForm.Add,
    ): Next<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> {
        if (!form.form.canSubmit) return Next(state)
        val addition = form.form.addition
        val write = Effect.Commit<OrderSourceManagementIntent>(
            key = OrderSourceEffectKey.SAVE,
            failureIntent = SaveFailed(LookupFormProblem.SAVE_FAILED),
        ) {
            when (val result = edits.addItem(LookupKind.ORDER_SOURCE, addition)) {
                is PersistenceResult.Success -> CommitResult.Completed(SaveSucceeded)

                is PersistenceResult.Failure ->
                    CommitResult.Failed(SaveFailed(LookupFormProblem.SAVE_FAILED), result.failure.faultCode)
            }
        }
        return Next(state.copy(form = OrderSourceManagementForm.Add(form.form.saving())), effects = listOf(write))
    }

    /**
     * 預檢編輯表單並寫入或詢問合併
     *
     * @param state 目前的狀態
     * @param form 編輯表單
     * @return 不能送出時不變
     */
    private fun submitEditing(
        state: OrderSourceManagementState,
        form: OrderSourceEditForm,
    ): Next<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> {
        if (!form.canSubmit) return Next(state)
        val cleared = form.copy(rejection = null, problem = null)
        return when (val submission = cleared.draft.submission()) {
            is OrderSourceSubmission.Reject -> Next(
                state.copy(form = OrderSourceManagementForm.Edit(cleared.copy(rejection = submission.rejection))),
            )

            OrderSourceSubmission.ConfirmMerge -> Next(
                state.copy(form = OrderSourceManagementForm.Edit(cleared.copy(isMergeConfirmationPresented = true))),
            )

            is OrderSourceSubmission.Update ->
                save(state, cleared, submission.base, submission.edited, OrderSourceCollisionPolicy.REFUSE)
        }
    }

    /**
     * 使用者確認合併後寫入
     *
     * @param state 目前的狀態
     * @return 沒有在詢問合併時不變
     */
    private fun merge(
        state: OrderSourceManagementState,
    ): Next<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> {
        val form = (state.form as? OrderSourceManagementForm.Edit)
            ?.form
            ?.takeIf { it.isMergeConfirmationPresented } ?: return Next(state)
        val cleared = form.copy(isMergeConfirmationPresented = false)
        return save(state, cleared, form.draft.base, form.draft.candidate(), OrderSourceCollisionPolicy.MERGE)
    }

    /**
     * 把表單改成存檔中並寫入
     *
     * @param state 目前的狀態
     * @param form 要送出的表單
     * @param base 開啟表單時的訂單來源
     * @param edited 更新後的內容
     * @param onCollision 撞名時的處理方式
     * @return 存檔中的狀態與寫入副作用
     */
    private fun save(
        state: OrderSourceManagementState,
        form: OrderSourceEditForm,
        base: OrderSourceInfo,
        edited: OrderSourceInfo,
        onCollision: OrderSourceCollisionPolicy,
    ): Next<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> {
        val write = Effect.Commit<OrderSourceManagementIntent>(
            key = OrderSourceEffectKey.SAVE,
            failureIntent = SaveFailed(LookupFormProblem.SAVE_FAILED),
        ) {
            commitResult(edits.updateOrderSource(base, edited, onCollision))
        }
        val saving = form.copy(isSaving = true, isDiscardConfirmationPresented = false)
        return Next(state.copy(form = OrderSourceManagementForm.Edit(saving)), effects = listOf(write))
    }

    /**
     * 寫入結果換成 [Effect.Commit] 的結果
     *
     * @param result 寫入的結果
     * @return 寫入完成或失敗
     */
    private fun commitResult(
        result: PersistenceResult<OrderSourceWriteOutcome>,
    ): CommitResult<OrderSourceManagementIntent> = when (result) {
        is PersistenceResult.Failure ->
            CommitResult.Failed(SaveFailed(LookupFormProblem.SAVE_FAILED), result.failure.faultCode)

        is PersistenceResult.Success -> when (val outcome = result.value) {
            is OrderSourceWriteOutcome.Written -> CommitResult.Completed(SaveSucceeded)

            is OrderSourceWriteOutcome.Rejected ->
                CommitResult.Failed(SaveRejected(outcome.rejection.toFormRejection()), ORDER_SOURCE_REJECTED_CODE)

            is OrderSourceWriteOutcome.Conflict -> CommitResult.Failed(
                SaveFailed(conflictProblem(isRemoved = outcome.current == null)),
                ORDER_SOURCE_CONFLICT_CODE,
            )
        }
    }

    /**
     * 使用者要求關閉表單
     *
     * @param state 目前的狀態
     * @return 存檔途中不變，有未儲存的變更時顯示確認，否則關閉
     */
    private fun cancel(
        state: OrderSourceManagementState,
    ): Next<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> =
        when (val current = state.form) {
            is OrderSourceManagementForm.Add -> {
                val remaining = current.form.closing()
                if (remaining == null) {
                    close(state)
                } else {
                    Next(state.copy(form = OrderSourceManagementForm.Add(remaining)))
                }
            }

            is OrderSourceManagementForm.Edit -> cancelEditing(state, current.form)

            null -> Next(state)
        }

    /**
     * 使用者要求關閉編輯表單
     *
     * @param state 目前的狀態
     * @param form 編輯表單
     * @return 存檔途中不變，有未儲存的變更時顯示確認並停止載入最新內容，否則關閉
     */
    private fun cancelEditing(
        state: OrderSourceManagementState,
        form: OrderSourceEditForm,
    ): Next<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> = when {
        form.isSaving -> Next(state)

        !form.hasUnsavedChanges -> close(state)

        else -> Next(
            state.copy(form = OrderSourceManagementForm.Edit(form.copy(isDiscardConfirmationPresented = true))),
            effects = listOf(Effect.Cancel(OrderSourceEffectKey.LOAD_FORM)),
        )
    }

    /**
     * 使用者確認捨棄變更
     *
     * @param state 目前的狀態
     * @return 沒有在確認時不變
     */
    private fun discard(
        state: OrderSourceManagementState,
    ): Next<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> {
        val isConfirming = when (val current = state.form) {
            is OrderSourceManagementForm.Add -> current.form.isDiscardConfirmationPresented
            is OrderSourceManagementForm.Edit -> current.form.isDiscardConfirmationPresented
            null -> false
        }
        return if (isConfirming) close(state) else Next(state)
    }

    /**
     * 關閉表單並停止它的讀取
     *
     * @param state 目前的狀態
     * @return 沒有表單的狀態
     */
    private fun close(
        state: OrderSourceManagementState,
    ): Next<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> =
        Next(state.copy(form = null), effects = listOf(Effect.Cancel(OrderSourceEffectKey.LOAD_FORM)))

    /**
     * 衝突後讀取目前的主檔
     *
     * @param state 目前的狀態
     * @return 清掉上一次載入失敗的原因並啟動讀取；沒有可以重新載入的表單時不變
     */
    private fun loadLatest(
        state: OrderSourceManagementState,
    ): Next<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> {
        val form = (state.form as? OrderSourceManagementForm.Edit)
            ?.form
            ?.takeIf { it.isReloadable } ?: return Next(state)
        val name = form.originalName
        val load = Effect.Run<OrderSourceManagementIntent>(
            key = OrderSourceEffectKey.LOAD_FORM,
            cancelInFlight = true,
            failureIntent = LatestLoadFailed(name),
        ) {
            emit(LatestCatalogReceived(name, fetchCurrentCatalog(edits, editFormCatalogKinds)))
        }
        val reloading = OrderSourceManagementForm.Edit(form.copy(problem = LookupFormProblem.CHANGED_ELSEWHERE))
        return Next(state.copy(form = reloading), effects = listOf(load))
    }
}
