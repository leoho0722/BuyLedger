package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.IdGenerator
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.CampaignSaveOutcome
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.EffectScope
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.faultCode
import kotlinx.coroutines.flow.first
import kotlin.time.Clock

/** 開團表單副作用的鍵 */
internal enum class CampaignFormEffectKey : EffectKey {

    /** 讀取要編輯的開團 */
    LOAD,

    /** 儲存開團 */
    SAVE,
}

/** 表單轉移的結果 */
private typealias FormNext = Next<CampaignEditFormState, CampaignEditFormIntent, CampaignEditFormOutput>

/**
 * 開團新增與編輯表單的邏輯
 *
 * 寫入時由資料庫檢查重名，以編輯前讀到的內容偵測別處的修改，並在寫入成功後要求行事曆提醒
 *
 * @property windowId 表單所屬的視窗
 * @property campaignId 要編輯的開團；新增時為 `null`
 * @property edits 開團的寫入
 * @property reminderLinks 提醒的查詢，只讀取一次決定表單的提醒欄位
 * @property reminderQueue App 共用的行事曆提醒
 * @property clock 現在時間的來源
 * @property calendarSource 裝置曆法設定的來源
 * @property idGenerator 新開團的識別碼
 */
internal class CampaignEditFormReducer(
    private val windowId: String,
    private val campaignId: String?,
    private val edits: CampaignEdits,
    private val reminderLinks: LedgerQuerySource<Map<String, CampaignReminderLink>>,
    private val reminderQueue: CampaignReminderQueue,
    private val clock: Clock,
    private val calendarSource: LedgerCalendarSource,
    private val idGenerator: IdGenerator,
) : Reducer<CampaignEditFormState, CampaignEditFormIntent, CampaignEditFormOutput> {

    /**
     * 新增時是預設內容，編輯時等待讀取
     *
     * @return 初始狀態
     */
    override fun initialState(): CampaignEditFormState {
        val draft = makeDraft(campaign = null, link = null)
        return CampaignEditFormState(
            isNewCampaign = campaignId == null,
            phase = if (campaignId == null) CampaignFormPhase.READY else CampaignFormPhase.LOADING,
            draft = draft,
            isNameTaken = false,
            problem = null,
            isSaving = false,
            isDiscardConfirmationPresented = false,
            baseline = CampaignFormBaseline(initialDraft = draft),
        )
    }

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態、要啟動的副作用與要送出的輸出
     */
    override fun reduce(state: CampaignEditFormState, intent: CampaignEditFormIntent): FormNext = when (intent) {
        FormStarted -> load(state, isReload = false)

        is CampaignEditFormIntent.NameChanged -> if (state.isEditable) {
            Next(state.copy(draft = state.draft.copy(name = intent.name), isNameTaken = false))
        } else {
            Next(state)
        }

        is CampaignEditFormIntent.OpenDateChanged ->
            edit(state) { it.copy(openDateEpochMillis = intent.epochMillis) }

        is CampaignEditFormIntent.CloseDateChanged ->
            edit(state) { it.copy(closeDateEpochMillis = intent.epochMillis) }

        is CampaignEditFormIntent.StatusSelected -> edit(state) { it.copy(status = intent.status) }

        is CampaignEditFormIntent.NotesChanged -> edit(state) { it.copy(notes = intent.notes) }

        is CampaignEditFormIntent.ReminderToggled -> edit(state) { it.copy(wantsReminder = intent.isEnabled) }

        is CampaignEditFormIntent.ReminderTimeChanged ->
            edit(state) { it.copy(reminderEpochMillis = intent.epochMillis) }

        CampaignEditFormIntent.SaveTapped -> save(state)

        CampaignEditFormIntent.CloseRequested -> close(state)

        CampaignEditFormIntent.DiscardConfirmed -> if (state.isDiscardConfirmationPresented) {
            Next(
                state.copy(isDiscardConfirmationPresented = false),
                outputs = listOf(CampaignEditFormOutput.CloseRequested),
            )
        } else {
            Next(state)
        }

        CampaignEditFormIntent.DiscardCancelled -> Next(state.copy(isDiscardConfirmationPresented = false))

        CampaignEditFormIntent.LatestContentRequested ->
            if (state.canLoadLatest) load(state, isReload = true) else Next(state)

        CampaignEditFormIntent.RetryRequested ->
            if (state.phase == CampaignFormPhase.LOAD_FAILED) load(state, isReload = false) else Next(state)

        is FormLoaded -> Next(
            state.copy(
                phase = CampaignFormPhase.READY,
                draft = intent.draft,
                isNameTaken = false,
                problem = null,
                isDiscardConfirmationPresented = false,
                baseline = CampaignFormBaseline(
                    base = intent.campaign,
                    initialDraft = intent.draft,
                    hadReminder = intent.hasReminder,
                ),
            ),
        )

        FormLoadFailed -> Next(state.copy(phase = CampaignFormPhase.LOAD_FAILED))

        FormCampaignMissing -> Next(state, outputs = listOf(CampaignEditFormOutput.CloseRequested))

        FormReloadFailed -> Next(
            state.copy(phase = CampaignFormPhase.READY, problem = CampaignFormProblem.RELOAD_FAILED),
        )

        FormReloadedMissing -> Next(
            state.copy(phase = CampaignFormPhase.READY, problem = CampaignFormProblem.REMOVED_ELSEWHERE),
        )

        is FormSaveSucceeded -> saved(state, intent)

        FormNameRejected -> Next(state.copy(isSaving = false, isNameTaken = true))

        FormSaveFailed -> Next(state.copy(isSaving = false, problem = CampaignFormProblem.SAVE_FAILED))

        is FormSaveConflicted -> Next(
            state.copy(
                isSaving = false,
                problem = if (intent.isRemoved) {
                    CampaignFormProblem.REMOVED_ELSEWHERE
                } else {
                    CampaignFormProblem.CHANGED_ELSEWHERE
                },
            ),
        )
    }

    /**
     * 欄位可以修改時套用變更
     *
     * @param state 目前的狀態
     * @param change 由目前的內容算出新內容
     * @return 欄位鎖住時狀態不變
     */
    private fun edit(state: CampaignEditFormState, change: (CampaignDraft) -> CampaignDraft): FormNext =
        if (state.isEditable) Next(state.copy(draft = change(state.draft))) else Next(state)

    /**
     * 開始儲存
     *
     * @param state 目前的狀態
     * @return 不能儲存時狀態不變
     */
    private fun save(state: CampaignEditFormState): FormNext {
        if (!state.canSave) return Next(state)
        return Next(
            state.copy(isSaving = true, problem = null, isNameTaken = false, isDiscardConfirmationPresented = false),
            effects = listOf(saveEffect(state.draft, state.baseline)),
        )
    }

    /**
     * 使用者要關閉表單
     *
     * @param state 目前的狀態
     * @return 儲存中忽略，有修改時詢問，否則要求關閉
     */
    private fun close(state: CampaignEditFormState): FormNext = when {
        state.isSaving -> Next(state)

        state.phase == CampaignFormPhase.READY && state.isDirty ->
            Next(state.copy(isDiscardConfirmationPresented = true))

        else -> Next(state, outputs = listOf(CampaignEditFormOutput.CloseRequested))
    }

    /**
     * 寫入成功：通知改名，再要求關閉；狀態保持儲存中，不能再送出
     *
     * @param state 目前的狀態
     * @param intent 寫入的開團與原本的名稱
     * @return 帶有輸出的結果
     */
    private fun saved(state: CampaignEditFormState, intent: FormSaveSucceeded): FormNext {
        val campaign = intent.campaign
        val previousName = intent.previousName
        val outputs = mutableListOf<CampaignEditFormOutput>()
        if (previousName != null && nameKey(previousName) != nameKey(campaign.name)) {
            outputs.add(CampaignEditFormOutput.CampaignRenamed(previousName, campaign.name))
        }
        outputs.add(CampaignEditFormOutput.Saved)
        return Next(state, outputs = outputs)
    }

    /**
     * 讀取要編輯的開團與它的提醒
     *
     * @param state 目前的狀態
     * @param isReload 是否為儲存衝突後載入最新內容
     * @return 進入讀取中並啟動讀取；新增表單狀態不變
     */
    private fun load(state: CampaignEditFormState, isReload: Boolean): FormNext {
        val id = campaignId ?: return Next(state)
        val failed: CampaignEditFormIntent = if (isReload) FormReloadFailed else FormLoadFailed
        val missing: CampaignEditFormIntent = if (isReload) FormReloadedMissing else FormCampaignMissing
        val effect = Effect.Run<CampaignEditFormIntent>(
            key = CampaignFormEffectKey.LOAD,
            cancelInFlight = true,
            failureIntent = failed,
        ) {
            when (val read = edits.fetchCurrentCampaigns()) {
                is PersistenceResult.Failure -> {
                    reportLoadFailure(read.failure.faultCode)
                    emit(failed)
                }

                is PersistenceResult.Success -> {
                    val campaign = read.value.firstOrNull { it.id == id }
                    if (campaign == null) {
                        emit(missing)
                    } else {
                        val link = readReminderLink(id)
                        emit(FormLoaded(campaign, makeDraft(campaign, link), hasReminder = link != null))
                    }
                }
            }
        }
        return Next(state.copy(phase = CampaignFormPhase.LOADING), effects = listOf(effect))
    }

    /**
     * 讀取這個開團的提醒
     *
     * @param id 開團的識別碼
     * @return 沒有提醒或讀取失敗時為 `null`
     */
    private suspend fun EffectScope<CampaignEditFormIntent>.readReminderLink(id: String): CampaignReminderLink? =
        when (val content = reminderLinks.results.first().content) {
            is PersistenceResult.Success -> content.value[id]

            is PersistenceResult.Failure -> {
                reportLoadFailure(content.failure.faultCode)
                null
            }
        }

    /**
     * 以現在時間與目前的曆法建立表單內容
     *
     * @param campaign 要編輯的開團；新增時為 `null`
     * @param link 開團的提醒；沒有時為 `null`
     * @return 表單內容
     */
    private fun makeDraft(campaign: Campaign?, link: CampaignReminderLink?): CampaignDraft {
        val settings = calendarSource.current()
        val calendar = LedgerCalendar.from(settings.timeZoneId, settings.firstWeekday)
        return campaignDraft(campaign, link, clock.now(), calendar)
    }

    /**
     * 儲存表單內容的寫入
     *
     * @param draft 送出時的表單內容
     * @param baseline 編輯前讀到的內容
     * @return 寫入副作用
     */
    private fun saveEffect(draft: CampaignDraft, baseline: CampaignFormBaseline): Effect<CampaignEditFormIntent> =
        Effect.Commit<CampaignEditFormIntent>(key = CampaignFormEffectKey.SAVE, failureIntent = FormSaveFailed) {
            write(draft, baseline)
        }

    /**
     * 寫入開團，改名時一併更新訂單上的名稱；寫入成功後在同一個寫入內要求提醒，表單關閉也不會漏掉
     *
     * @param draft 送出時的表單內容
     * @param baseline 編輯前讀到的內容
     * @return 寫入的結果
     */
    private suspend fun write(
        draft: CampaignDraft,
        baseline: CampaignFormBaseline,
    ): CommitResult<CampaignEditFormIntent> {
        val base = baseline.base
        val campaign = draft.toCampaign(id = base?.id ?: idGenerator.newId(), base = base)
        val isRenamed = base != null && nameKey(base.name) != nameKey(campaign.name)
        val result = if (base != null && isRenamed) {
            edits.renameCampaign(campaign, base)
        } else {
            edits.saveCampaign(campaign, base)
        }
        return when (result) {
            is PersistenceResult.Failure -> CommitResult.Failed(FormSaveFailed, result.failure.faultCode)

            is PersistenceResult.Success -> when (val outcome = result.value) {
                CampaignSaveOutcome.Saved -> {
                    requestReminder(campaign, draft, baseline)
                    CommitResult.Completed(FormSaveSucceeded(campaign, base?.name))
                }

                CampaignSaveOutcome.NameTaken -> CommitResult.Failed(FormNameRejected, "CampaignNameTaken")

                is CampaignSaveOutcome.Conflict -> if (outcome.current == null) {
                    CommitResult.Failed(FormSaveConflicted(isRemoved = true), "CampaignRemovedElsewhere")
                } else {
                    CommitResult.Failed(FormSaveConflicted(isRemoved = false), "CampaignConflict")
                }
            }
        }
    }

    /**
     * 要求建立、重建或移除行事曆提醒；結果由同一個視窗的清單告知
     *
     * @param campaign 寫入的開團
     * @param draft 送出時的表單內容
     * @param baseline 編輯前讀到的內容
     */
    private fun requestReminder(
        campaign: Campaign,
        draft: CampaignDraft,
        baseline: CampaignFormBaseline,
    ) {
        // 表單沒看到提醒、使用者也沒開啟時不要求，讀取提醒失敗才不會把既有提醒移除
        if (!draft.wantsReminder && !baseline.hadReminder) return
        val request = CampaignReminderRequest(
            campaignId = campaign.id,
            campaignName = campaign.name,
            previousName = baseline.base?.name,
            wantsReminder = draft.wantsReminder,
            reminderEpochMillis = draft.reminderEpochMillis,
        )
        reminderQueue.request(request, windowId)
    }
}
