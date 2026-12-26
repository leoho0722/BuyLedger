package com.leoho.buyledger.shared.presentation.lookups.management

import com.leoho.buyledger.shared.data.LedgerManagedLookupKind
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.data.LookupRenameOutcome
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.LookupManagedKind
import com.leoho.buyledger.shared.domain.names
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.faultCode
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.lookups.emptyLookupAddForm
import com.leoho.buyledger.shared.presentation.observeLookupCatalog
import com.leoho.buyledger.shared.presentation.reloadLedger

/** 類別與對帳狀態管理畫面副作用的鍵 */
internal enum class LookupManagementEffectKey : EffectKey {

    /** 訂閱主檔的查詢，直到 Store 關閉 */
    OBSERVE_CATALOG,

    /** 要求查詢重新讀取 */
    RELOAD_CATALOG,

    /** 新增項目 */
    ADD_ITEM,

    /** 改名 */
    RENAME_ITEM,

    /** 刪除項目 */
    DELETE_ITEM,
}

/**
 * 類別與對帳狀態管理畫面的邏輯：訂閱主檔，新增、改名與刪除項目
 *
 * 寫入成功後清單由訂閱更新
 *
 * @property lookups 全部主檔的查詢
 * @property edits 主檔的寫入
 * @param kind 畫面管理的主檔種類
 */
internal class LookupManagementReducer(
    private val lookups: LedgerQuerySource<LookupCatalogReadResult>,
    private val edits: LookupEdits,
    kind: LedgerManagedLookupKind,
) : Reducer<LookupManagementState, LookupManagementIntent, LookupManagementOutput> {

    /** 寫入使用的主檔種類 */
    private val managedKind: LookupManagedKind = when (kind) {
        LedgerManagedLookupKind.CATEGORY -> LookupManagedKind.CATEGORY
        LedgerManagedLookupKind.RECONCILIATION_STATUS -> LookupManagedKind.RECONCILIATION_STATUS
    }

    /** 判斷讀取失敗使用的主檔種類 */
    private val catalogKind: LookupCatalogKind = when (kind) {
        LedgerManagedLookupKind.CATEGORY -> LookupCatalogKind.CATEGORY
        LedgerManagedLookupKind.RECONCILIATION_STATUS -> LookupCatalogKind.RECONCILIATION_STATUS
    }

    /**
     * 還沒有讀到主檔的狀態
     *
     * @return 載入中，沒有表單與通知
     */
    override fun initialState(): LookupManagementState = LookupManagementState(
        content = LookupManagementContent.Loading,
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
        state: LookupManagementState,
        intent: LookupManagementIntent,
    ): Next<LookupManagementState, LookupManagementIntent, LookupManagementOutput> = when (intent) {
        Started -> Next(state, effects = listOf(observeCatalog()))
        is CatalogReceived -> Next(state.copy(content = contentAfterReading(state.content, intent.result)))
        CatalogLoadFailed -> Next(state.copy(content = contentAfterFailure(state.content)))
        LookupManagementIntent.RetryRequested -> retry(state)
        LookupManagementIntent.AddTapped ->
            Next(state.presenting(LookupManagementForm.Add(emptyLookupAddForm(hasClassification = false))))
        is LookupManagementIntent.RenameTapped -> Next(state.presenting(renameForm(intent.name)))
        is LookupManagementIntent.NameChanged -> Next(state.copy(form = state.form?.withName(intent.name)))
        LookupManagementIntent.SaveTapped -> save(state)
        LookupManagementIntent.CancelTapped -> Next(state.copy(form = state.form?.closing()))
        LookupManagementIntent.DiscardConfirmed -> Next(state.discardingForm())
        LookupManagementIntent.DiscardCancelled -> Next(state.copy(form = state.form?.keepingInput()))
        is LookupManagementIntent.DeleteTapped ->
            Next(if (state.form == null) state.copy(deletionCandidate = intent.name) else state)
        LookupManagementIntent.DeleteConfirmed -> delete(state)
        LookupManagementIntent.DeleteCancelled -> Next(state.copy(deletionCandidate = null))
        LookupManagementIntent.NoticeDismissed -> Next(state.copy(notice = null))
        SaveSucceeded -> Next(state.copy(form = null))
        is SaveFailed -> Next(state.copy(form = state.form?.failed(intent.problem)))
        DeleteSucceeded -> Next(state)
        DeleteFailed -> Next(state.copy(notice = LookupManagementNotice.DELETE_FAILED))
    }

    /**
     * 訂閱主檔的查詢，每次讀取的結果回報成一個意圖
     *
     * @return 訂閱的副作用
     */
    private fun observeCatalog(): Effect<LookupManagementIntent> = observeLookupCatalog<LookupManagementIntent>(
        key = LookupManagementEffectKey.OBSERVE_CATALOG,
        source = lookups,
        kinds = listOf(catalogKind),
        loadFailed = CatalogLoadFailed,
        received = ::CatalogReceived,
    )

    /**
     * 讀到主檔後的清單內容
     *
     * @param current 目前的內容
     * @param result 讀到的主檔
     * @return 這一種主檔讀取成功時是讀到的名稱，失敗時同 [contentAfterFailure]
     */
    private fun contentAfterReading(
        current: LookupManagementContent,
        result: LookupCatalogReadResult,
    ): LookupManagementContent = if (catalogKind in result.failures) {
        contentAfterFailure(current)
    } else {
        LookupManagementContent.Loaded(result.catalog.names(managedKind.lookupKind), isRefreshFailed = false)
    }

    /**
     * 讀取失敗後的清單內容
     *
     * @param current 目前的內容
     * @return 已經有內容時保留並標示失敗，否則是載入失敗
     */
    private fun contentAfterFailure(current: LookupManagementContent): LookupManagementContent =
        if (current is LookupManagementContent.Loaded) {
            current.copy(isRefreshFailed = true)
        } else {
            LookupManagementContent.Failed
        }

    /**
     * 要求重新讀取主檔；失敗的訊息留到讀取成功
     *
     * @param state 目前的狀態
     * @return 狀態不變，並要求查詢重新讀取
     */
    private fun retry(
        state: LookupManagementState,
    ): Next<LookupManagementState, LookupManagementIntent, LookupManagementOutput> {
        val reload = reloadLedger<LookupManagementIntent>(
            LookupManagementEffectKey.RELOAD_CATALOG,
            listOf(lookups),
            CatalogLoadFailed,
        )
        return Next(state, effects = listOf(reload))
    }

    /**
     * 送出開啟中的表單；不能送出時不變，存檔途中的第二次送出因此不會寫入
     *
     * @param state 目前的狀態
     * @return 表單改成存檔中，並啟動對應的寫入
     */
    private fun save(
        state: LookupManagementState,
    ): Next<LookupManagementState, LookupManagementIntent, LookupManagementOutput> {
        return when (val form = state.form) {
            is LookupManagementForm.Add -> if (form.form.canSubmit) {
                Next(
                    state.copy(form = LookupManagementForm.Add(form.form.saving())),
                    effects = listOf(addItem(form.form.addition)),
                )
            } else {
                Next(state)
            }
            is LookupManagementForm.Rename -> if (form.form.canSubmit) {
                val saving = form.form.copy(isSaving = true, isDiscardConfirmationPresented = false, problem = null)
                Next(
                    state.copy(form = LookupManagementForm.Rename(saving)),
                    effects = listOf(renameItem(form.form.rename)),
                )
            } else {
                Next(state)
            }
            null -> Next(state)
        }
    }

    /**
     * 刪除正在確認的項目
     *
     * @param state 目前的狀態
     * @return 關閉確認並啟動刪除；沒有正在確認的項目時不變
     */
    private fun delete(
        state: LookupManagementState,
    ): Next<LookupManagementState, LookupManagementIntent, LookupManagementOutput> {
        val name = state.deletionCandidate ?: return Next(state)
        return Next(state.copy(deletionCandidate = null), effects = listOf(removeItem(name)))
    }

    /**
     * 新增項目的寫入
     *
     * @param addition 要新增的內容
     * @return 寫入的副作用
     */
    private fun addItem(addition: LookupItemAddition): Effect<LookupManagementIntent> =
        Effect.Commit<LookupManagementIntent>(
            key = LookupManagementEffectKey.ADD_ITEM,
            failureIntent = SaveFailed(LookupFormProblem.SAVE_FAILED),
        ) {
            when (val result = edits.addItem(managedKind.lookupKind, addition)) {
                is PersistenceResult.Success -> CommitResult.Completed(SaveSucceeded)
                is PersistenceResult.Failure ->
                    CommitResult.Failed(SaveFailed(LookupFormProblem.SAVE_FAILED), result.failure.faultCode)
            }
        }

    /**
     * 改名的寫入；原本的名稱已在別處改過或刪除時是衝突
     *
     * @param rename 原本的名稱與新名稱
     * @return 寫入的副作用
     */
    private fun renameItem(rename: LookupItemRename): Effect<LookupManagementIntent> =
        Effect.Commit<LookupManagementIntent>(
            key = LookupManagementEffectKey.RENAME_ITEM,
            failureIntent = SaveFailed(LookupFormProblem.SAVE_FAILED),
        ) {
            when (val result = edits.renameItem(managedKind, rename)) {
                is PersistenceResult.Success -> when (result.value) {
                    LookupRenameOutcome.Conflict -> CommitResult.Failed(
                        SaveFailed(LookupFormProblem.REMOVED_ELSEWHERE),
                        "LookupRenameConflict",
                    )
                    is LookupRenameOutcome.Written, null -> CommitResult.Completed(SaveSucceeded)
                }
                is PersistenceResult.Failure ->
                    CommitResult.Failed(SaveFailed(LookupFormProblem.SAVE_FAILED), result.failure.faultCode)
            }
        }

    /**
     * 刪除項目的寫入
     *
     * @param name 要刪除的名稱
     * @return 寫入的副作用
     */
    private fun removeItem(name: String): Effect<LookupManagementIntent> = Effect.Commit<LookupManagementIntent>(
        key = LookupManagementEffectKey.DELETE_ITEM,
        failureIntent = DeleteFailed,
    ) {
        when (val result = edits.removeItem(managedKind.lookupKind, name)) {
            is PersistenceResult.Success -> CommitResult.Completed(DeleteSucceeded)
            is PersistenceResult.Failure -> CommitResult.Failed(DeleteFailed, result.failure.faultCode)
        }
    }
}

/**
 * 開啟一個表單；已經開著表單或正在確認刪除時不變
 *
 * @param form 要開啟的表單
 * @return 新的狀態
 */
private fun LookupManagementState.presenting(form: LookupManagementForm): LookupManagementState =
    if (this.form == null && deletionCandidate == null) copy(form = form) else this

/**
 * 使用者確認捨棄輸入
 *
 * @return 沒有表單的狀態；沒有在確認捨棄時不變
 */
private fun LookupManagementState.discardingForm(): LookupManagementState {
    val isConfirming = when (val current = form) {
        is LookupManagementForm.Add -> current.form.isDiscardConfirmationPresented
        is LookupManagementForm.Rename -> current.form.isDiscardConfirmationPresented
        null -> false
    }
    return if (isConfirming) copy(form = null) else this
}

/**
 * 剛開啟的改名表單
 *
 * @param name 要改名的項目
 * @return 輸入框帶著原名稱的表單
 */
private fun renameForm(name: String): LookupManagementForm = LookupManagementForm.Rename(
    LookupRenameForm(
        originalName = name,
        name = name,
        isSaving = false,
        isDiscardConfirmationPresented = false,
        problem = null,
    ),
)

/**
 * 換掉輸入中的名稱；存檔途中不變
 *
 * @param name 新的輸入
 * @return 新的表單
 */
private fun LookupManagementForm.withName(name: String): LookupManagementForm = when (this) {
    is LookupManagementForm.Add -> if (form.isSaving) this else LookupManagementForm.Add(form.copy(name = name))
    is LookupManagementForm.Rename ->
        if (form.isSaving) this else LookupManagementForm.Rename(form.copy(name = name))
}

/**
 * 使用者要求關閉表單
 *
 * @return 還不能關閉時的表單：存檔途中不變，有未儲存的輸入時顯示確認；可以關閉時是 `null`
 */
private fun LookupManagementForm.closing(): LookupManagementForm? = when (this) {
    is LookupManagementForm.Add -> form.closing()?.let(LookupManagementForm::Add)
    is LookupManagementForm.Rename -> when {
        form.isSaving -> this
        form.hasUnsavedChanges -> LookupManagementForm.Rename(form.copy(isDiscardConfirmationPresented = true))
        else -> null
    }
}

/**
 * 使用者選擇繼續編輯
 *
 * @return 收起捨棄確認、保留輸入的表單
 */
private fun LookupManagementForm.keepingInput(): LookupManagementForm = when (this) {
    is LookupManagementForm.Add -> LookupManagementForm.Add(form.copy(isDiscardConfirmationPresented = false))
    is LookupManagementForm.Rename ->
        LookupManagementForm.Rename(form.copy(isDiscardConfirmationPresented = false))
}

/**
 * 寫入沒有完成，保留輸入
 *
 * @param problem 沒有完成的原因
 * @return 顯示原因、不在存檔中的表單
 */
private fun LookupManagementForm.failed(problem: LookupFormProblem): LookupManagementForm = when (this) {
    is LookupManagementForm.Add -> LookupManagementForm.Add(form.failed(problem))
    is LookupManagementForm.Rename ->
        LookupManagementForm.Rename(form.copy(isSaving = false, problem = problem))
}
