package com.leoho.buyledger.shared.presentation.lookups.feeitems

import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.FeeItemWriteOutcome
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.faultCode
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.lookups.LookupNotice
import com.leoho.buyledger.shared.presentation.lookups.conflictProblem
import com.leoho.buyledger.shared.presentation.lookups.fetchCurrentCatalog
import com.leoho.buyledger.shared.presentation.observeLookupCatalog
import com.leoho.buyledger.shared.presentation.reloadLedger

/** 費用項目管理畫面副作用的鍵 */
internal enum class FeeItemEffectKey : EffectKey {

    /** 訂閱主檔的查詢，直到 Store 關閉 */
    OBSERVE_CATALOG,

    /** 要求查詢重新讀取 */
    RELOAD_CATALOG,

    /** 為開啟表單或載入最新內容讀取目前的主檔 */
    LOAD_FORM,

    /** 寫入表單的內容 */
    SAVE,

    /** 刪除費用項目 */
    DELETE,
}

/** 寫入被業務規則拒絕時記進 log 的代碼 */
internal const val FEE_ITEM_REJECTED_CODE = "FEE_ITEM_REJECTED"

/** 寫入衝突時記進 log 的代碼 */
internal const val FEE_ITEM_CONFLICT_CODE = "FEE_ITEM_CONFLICT"

/**
 * 費用項目管理畫面的邏輯：清單、新增與編輯表單、刪除確認與失敗通知
 *
 * 寫入成功後不自己更新清單，由主檔查詢的訂閱收到新內容
 *
 * @property lookups 全部主檔的查詢
 * @property edits 主檔的寫入與單次讀取
 * @property nameCollator 名稱的排序規則
 */
internal class FeeItemManagementReducer(
    private val lookups: LedgerQuerySource<LookupCatalogReadResult>,
    private val edits: LookupEdits,
    private val nameCollator: NameCollator,
) : Reducer<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput> {

    /**
     * 還沒讀到主檔的狀態
     *
     * @return 載入中，沒有表單、確認與通知
     */
    override fun initialState(): FeeItemManagementState = FeeItemManagementState(
        content = FeeItemManagementContent.Loading,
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
        state: FeeItemManagementState,
        intent: FeeItemManagementIntent,
    ): Next<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput> = when (intent) {
        Started -> Next(state, effects = listOf(observeCatalog()))
        is CatalogReceived -> Next(state.receiving(intent.result, nameCollator))
        CatalogLoadFailed -> Next(state.receivingFailure())
        FeeItemManagementIntent.RetryRequested -> Next(state, effects = listOf(reloadCatalog()))
        FeeItemManagementIntent.AddTapped -> openAdding(state)
        is FeeItemManagementIntent.EditTapped -> loadForEditing(state, intent.name)
        is EditCatalogReceived -> Next(state.opening(intent.name, intent.result))
        EditLoadFailed -> Next(if (state.canPresent) state.noticing(LookupNotice.OPEN_FAILED) else state)
        is FeeItemManagementIntent.DeleteTapped -> confirmDeletion(state, intent.name)
        FeeItemManagementIntent.DeleteConfirmed -> delete(state)
        FeeItemManagementIntent.DeleteCancelled -> Next(state.copy(deletionCandidate = null))
        DeleteSucceeded -> Next(state)
        DeleteFailed -> Next(state.noticing(LookupNotice.DELETE_FAILED))
        FeeItemManagementIntent.NoticeDismissed -> Next(state.copy(notice = null))
        is FeeItemManagementIntent.NameChanged -> Next(state.editingForm { copy(name = intent.name) })
        is FeeItemManagementIntent.CalculationSelected ->
            Next(state.editingForm { copy(calculation = intent.calculation) })
        is FeeItemManagementIntent.RateBaseSelected -> Next(state.editingForm { copy(rateBase = intent.rateBase) })
        is FeeItemManagementIntent.RoundingSelected -> Next(state.editingForm { copy(rounding = intent.rounding) })
        is FeeItemManagementIntent.ValueChanged -> Next(state.typingValue(intent.value))
        is FeeItemManagementIntent.AppliesToNewOrdersChanged ->
            Next(state.editingForm { copy(appliesToNewOrders = intent.isOn) })
        FeeItemManagementIntent.SaveTapped -> submit(state)
        FeeItemManagementIntent.MergeKeepingExistingConfirmed ->
            merge(state, FeeItemCollisionPolicy.MERGE_KEEPING_EXISTING)
        FeeItemManagementIntent.MergeUsingEditedConfirmed -> merge(state, FeeItemCollisionPolicy.MERGE_USING_EDITED)
        FeeItemManagementIntent.MergeCancelled ->
            Next(state.updatingForm { copy(isMergeConfirmationPresented = false) })
        FeeItemManagementIntent.CancelTapped -> cancel(state)
        FeeItemManagementIntent.DiscardConfirmed ->
            if (state.openForm?.isDiscardConfirmationPresented == true) close(state) else Next(state)
        FeeItemManagementIntent.DiscardCancelled ->
            Next(state.updatingForm { copy(isDiscardConfirmationPresented = false) })
        FeeItemManagementIntent.LoadLatestTapped -> loadLatest(state)
        is LatestCatalogReceived -> Next(state.replacingBase(intent.name, intent.result))
        is LatestLoadFailed -> Next(
            state.updatingForm {
                if (originalName == intent.name) copy(problem = LookupFormProblem.RELOAD_FAILED) else this
            },
        )
        SaveSucceeded -> Next(state.finishingSave { null })
        is SaveFailed -> Next(state.finishingSave { copy(isSaving = false, problem = intent.problem) })
        is SaveRejected -> Next(state.finishingSave { copy(isSaving = false, rejection = intent.rejection) })
    }

    /**
     * 訂閱主檔
     *
     * @return 訂閱的副作用
     */
    private fun observeCatalog(): Effect<FeeItemManagementIntent> =
        observeLookupCatalog<FeeItemManagementIntent>(
            key = FeeItemEffectKey.OBSERVE_CATALOG,
            source = lookups,
            kinds = listOf(LookupCatalogKind.FEE_ITEM),
            loadFailed = CatalogLoadFailed,
            received = ::CatalogReceived,
        )

    /**
     * 要求主檔重新讀取
     *
     * @return 重新讀取的副作用
     */
    private fun reloadCatalog(): Effect<FeeItemManagementIntent> = reloadLedger<FeeItemManagementIntent>(
        key = FeeItemEffectKey.RELOAD_CATALOG,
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
        state: FeeItemManagementState,
    ): Next<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput> =
        if (state.canPresent) {
            Next(
                state.withForm(addingFeeItemForm(state.catalog)),
                effects = listOf(Effect.Cancel(FeeItemEffectKey.LOAD_FORM)),
            )
        } else {
            Next(state)
        }

    /**
     * 讀取目前的主檔，讀到後才開啟編輯表單
     *
     * @param state 目前的狀態
     * @param name 要編輯的費用項目名稱
     * @return 已經有表單或刪除確認時不讀取；否則取消前一次讀取並啟動新的
     */
    private fun loadForEditing(
        state: FeeItemManagementState,
        name: String,
    ): Next<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput> {
        if (!state.canPresent) return Next(state)
        val load = Effect.Run<FeeItemManagementIntent>(
            key = FeeItemEffectKey.LOAD_FORM,
            cancelInFlight = true,
            failureIntent = EditLoadFailed,
        ) {
            emit(EditCatalogReceived(name, fetchCurrentCatalog(edits, listOf(LookupCatalogKind.FEE_ITEM))))
        }
        return Next(state, effects = listOf(load))
    }

    /**
     * 開啟刪除確認，取消還在讀取的編輯表單
     *
     * @param state 目前的狀態
     * @param name 要刪除的費用項目名稱
     * @return 已經有表單或刪除確認時不變
     */
    private fun confirmDeletion(
        state: FeeItemManagementState,
        name: String,
    ): Next<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput> =
        if (state.canPresent) {
            Next(state.copy(deletionCandidate = name), effects = listOf(Effect.Cancel(FeeItemEffectKey.LOAD_FORM)))
        } else {
            Next(state)
        }

    /**
     * 刪除確認中的費用項目
     *
     * @param state 目前的狀態
     * @return 沒有要刪除的項目時不變
     */
    private fun delete(
        state: FeeItemManagementState,
    ): Next<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput> {
        val name = state.deletionCandidate ?: return Next(state)
        val write = Effect.Commit<FeeItemManagementIntent>(
            key = FeeItemEffectKey.DELETE,
            failureIntent = DeleteFailed,
        ) {
            when (val result = edits.removeFeeItem(name)) {
                is PersistenceResult.Success -> CommitResult.Completed(DeleteSucceeded)
                is PersistenceResult.Failure -> CommitResult.Failed(DeleteFailed, result.failure.faultCode)
            }
        }
        return Next(state.copy(deletionCandidate = null), effects = listOf(write))
    }

    /**
     * 按下儲存：預檢通過就寫入
     *
     * @param state 目前的狀態
     * @return 不能送出時不變
     */
    private fun submit(
        state: FeeItemManagementState,
    ): Next<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput> {
        val form = state.openForm?.takeIf { it.canSubmit }?.copy(rejection = null, problem = null) ?: return Next(state)
        return when (val submission = form.submission(nameCollator)) {
            is FeeItemSubmission.Reject -> Next(state.withForm(form.copy(rejection = submission.rejection)))
            FeeItemSubmission.ConfirmMerge -> Next(state.withForm(form.copy(isMergeConfirmationPresented = true)))
            is FeeItemSubmission.Add -> save(state, form) { edits.addFeeItem(submission.feeItem) }
            is FeeItemSubmission.Update -> save(state, form) {
                edits.updateFeeItem(submission.base, submission.edited, FeeItemCollisionPolicy.REFUSE)
            }
        }
    }

    /**
     * 使用者確認合併後寫入
     *
     * @param state 目前的狀態
     * @param policy 合併後保留哪一邊的設定
     * @return 沒有在詢問合併時不變
     */
    private fun merge(
        state: FeeItemManagementState,
        policy: FeeItemCollisionPolicy,
    ): Next<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput> {
        val form = state.openForm?.takeIf { it.isMergeConfirmationPresented } ?: return Next(state)
        val base = form.base ?: return Next(state)
        val edited = form.candidate()
        return save(state, form.copy(isMergeConfirmationPresented = false)) {
            edits.updateFeeItem(base, edited, policy)
        }
    }

    /**
     * 把表單改成存檔中並寫入
     *
     * @param state 目前的狀態
     * @param form 要送出的表單
     * @param write 寫入的操作
     * @return 存檔中的狀態與寫入副作用
     */
    private fun save(
        state: FeeItemManagementState,
        form: FeeItemForm,
        write: suspend () -> PersistenceResult<FeeItemWriteOutcome>,
    ): Next<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput> {
        val commit = Effect.Commit<FeeItemManagementIntent>(
            key = FeeItemEffectKey.SAVE,
            failureIntent = SaveFailed(LookupFormProblem.SAVE_FAILED),
        ) {
            commitResult(write())
        }
        return Next(
            state.withForm(form.copy(isSaving = true, isDiscardConfirmationPresented = false)),
            effects = listOf(commit),
        )
    }

    /**
     * 寫入結果換成 [Effect.Commit] 的結果
     *
     * @param result 寫入的結果
     * @return 寫入完成或失敗
     */
    private fun commitResult(
        result: PersistenceResult<FeeItemWriteOutcome>,
    ): CommitResult<FeeItemManagementIntent> = when (result) {
        is PersistenceResult.Failure ->
            CommitResult.Failed(SaveFailed(LookupFormProblem.SAVE_FAILED), result.failure.faultCode)
        is PersistenceResult.Success -> when (val outcome = result.value) {
            is FeeItemWriteOutcome.Written -> CommitResult.Completed(SaveSucceeded)
            is FeeItemWriteOutcome.Rejected ->
                CommitResult.Failed(SaveRejected(outcome.rejection.toFormRejection()), FEE_ITEM_REJECTED_CODE)
            is FeeItemWriteOutcome.Conflict -> CommitResult.Failed(
                SaveFailed(conflictProblem(isRemoved = outcome.current == null)),
                FEE_ITEM_CONFLICT_CODE,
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
        state: FeeItemManagementState,
    ): Next<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput> {
        val form = state.openForm?.takeIf { !it.isSaving } ?: return Next(state)
        if (!form.hasUnsavedChanges) return close(state)
        return Next(
            state.withForm(form.copy(isDiscardConfirmationPresented = true)),
            effects = listOf(Effect.Cancel(FeeItemEffectKey.LOAD_FORM)),
        )
    }

    /**
     * 關閉表單並停止它的讀取
     *
     * @param state 目前的狀態
     * @return 沒有表單的狀態
     */
    private fun close(
        state: FeeItemManagementState,
    ): Next<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput> =
        Next(state.copy(form = null), effects = listOf(Effect.Cancel(FeeItemEffectKey.LOAD_FORM)))

    /**
     * 衝突後讀取目前的主檔
     *
     * @param state 目前的狀態
     * @return 清掉上一次載入失敗的原因並啟動讀取；沒有可以重新載入的表單時不變
     */
    private fun loadLatest(
        state: FeeItemManagementState,
    ): Next<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput> {
        val form = state.openForm?.takeIf { it.isReloadable } ?: return Next(state)
        val name = form.originalName ?: return Next(state)
        val load = Effect.Run<FeeItemManagementIntent>(
            key = FeeItemEffectKey.LOAD_FORM,
            cancelInFlight = true,
            failureIntent = LatestLoadFailed(name),
        ) {
            emit(LatestCatalogReceived(name, fetchCurrentCatalog(edits, listOf(LookupCatalogKind.FEE_ITEM))))
        }
        val reloading = form.copy(problem = LookupFormProblem.CHANGED_ELSEWHERE)
        return Next(state.withForm(reloading), effects = listOf(load))
    }
}
