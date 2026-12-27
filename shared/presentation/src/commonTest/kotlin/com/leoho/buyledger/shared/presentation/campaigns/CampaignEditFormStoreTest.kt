@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.CalendarReminder
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.IdGenerator
import com.leoho.buyledger.shared.data.CampaignSaveOutcome
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.presentation.FakeLedgerQuerySource
import com.leoho.buyledger.shared.presentation.RecordingFaultReporter
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.StoreTester
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.statistics.AdjustableCalendarSource
import com.leoho.buyledger.shared.presentation.statistics.AdjustableClock
import com.leoho.buyledger.shared.presentation.statistics.makeCampaign
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import com.leoho.buyledger.shared.presentation.testStore
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest

/** 開團表單的 `StoreTester` */
private typealias FormTester = StoreTester<CampaignEditFormState, CampaignEditFormIntent, CampaignEditFormOutput>

/** 測試開團新增與編輯表單的 Store：讀取、輸入、重名、儲存、要求行事曆提醒、衝突與關閉 */
class CampaignEditFormStoreTest {

    /** 現在時間，台北 2026-05-12 10:00 */
    private val clock = AdjustableClock(taipeiTime("2026-05-12T10:00:00"))

    /** 台北的曆法設定 */
    private val calendarSource = AdjustableCalendarSource()

    /** 由測試送出結果的提醒查詢 */
    private val linkSource = FakeLedgerQuerySource<Map<String, CampaignReminderLink>>()

    /** 編輯中的開團，結單日 2026-05-20 */
    private val campaign = makeCampaign("A團").copy(closeDate = taipeiTime("2026-05-20T12:00:00"), notes = "備註")

    /** 開團寫入的替身 */
    private val edits = FakeCampaignEdits(listOf(campaign))

    /** 處理提醒時的讀寫，和表單的寫入分開，沒有要求提醒時就沒有任何呼叫 */
    private val reminderEdits = FakeCampaignEdits(listOf(campaign))

    /** 和 [reminderEdits] 共用呼叫紀錄的行事曆 */
    private val scheduler = FakeCalendarReminderScheduler(reminderEdits.calls)

    /** [campaign] 的提醒 */
    private val oldLink = CampaignReminderLink(campaign.id, "event-old", taipeiTime("2026-05-19T20:15:00"))

    /** 編輯 [campaign] 而且有提醒時的表單內容 */
    private val editDraft = CampaignDraft(
        name = "A團",
        openDateEpochMillis = campaign.openDate.toEpochMilliseconds(),
        closeDateEpochMillis = millis("2026-05-20T12:00:00"),
        status = CampaignStatus.ONGOING,
        notes = "備註",
        wantsReminder = true,
        reminderEpochMillis = millis("2026-05-19T20:15:00"),
    )

    /** 沒有提醒時的表單內容，提醒時間是結單日上午 9 點 */
    private val plainDraft = editDraft.copy(wantsReminder = false, reminderEpochMillis = millis("2026-05-20T09:00:00"))

    /** 新增表單的內容 */
    private val newDraft = CampaignDraft(
        name = "",
        openDateEpochMillis = clock.instant.toEpochMilliseconds(),
        closeDateEpochMillis = clock.instant.toEpochMilliseconds(),
        status = CampaignStatus.ONGOING,
        notes = "",
        wantsReminder = false,
        reminderEpochMillis = millis("2026-05-12T09:00:00"),
    )

    /** 驗證新增表單的日期是現在、提醒時間是今天上午 9 點 */
    @Test
    fun initialState_新增表單_帶預設內容() = runTest {
        // Given / When
        val state = makeReducer(campaignId = null).initialState()

        // Then
        assertEquals(newDraft, state.draft)
        assertEquals(CampaignFormPhase.READY, state.phase)
        assertEquals(true, state.isNewCampaign)
        assertFalse(state.canSave)
    }

    /** 驗證編輯有提醒的開團時帶入開團內容與提醒時間 */
    @Test
    fun results_編輯有提醒的開團_帶入開團與提醒時間() = testForm {
        // Given / When / Then
        loadCampaign()
    }

    /** 驗證沒有提醒時不開啟提醒，時間取結單日上午 9 點 */
    @Test
    fun results_編輯沒有提醒的開團_取結單日上午九點() = testForm {
        // Given / When / Then
        loadCampaign(draft = plainDraft, link = null)
    }

    /** 驗證沒有結單日的開團結單日取現在，提醒取今天上午 9 點 */
    @Test
    fun results_編輯沒有結單日的開團_結單日取現在() = testForm {
        // Given
        val open = campaign.copy(closeDate = null)
        edits.campaigns = listOf(open)
        linkSource.succeed(emptyMap())
        val draft = plainDraft.copy(
            closeDateEpochMillis = clock.instant.toEpochMilliseconds(),
            reminderEpochMillis = millis("2026-05-12T09:00:00"),
        )

        // When
        send(FormStarted)

        // Then
        receive(FormLoaded(open, draft, hasReminder = false)) {
            copy(phase = CampaignFormPhase.READY, draft = draft, inputs = CampaignFormInputs(open, draft, false))
        }
    }

    /** 驗證讀取失敗時顯示失敗，重試後讀到內容 */
    @Test
    fun results_讀取失敗_顯示失敗並可重試() = testForm {
        // Given
        edits.readResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        send(FormStarted)
        receive(FormLoadFailed) { copy(phase = CampaignFormPhase.LOAD_FAILED) }
        expectFault(StoreFaultKind.LOAD_FAILED)

        // When
        edits.readResult = null
        linkSource.succeed(mapOf(campaign.id to oldLink))
        send(CampaignEditFormIntent.RetryRequested) { copy(phase = CampaignFormPhase.LOADING) }

        // Then
        receive(FormLoaded(campaign, editDraft, hasReminder = true)) {
            copy(
                phase = CampaignFormPhase.READY,
                draft = editDraft,
                inputs = CampaignFormInputs(campaign, editDraft, true),
            )
        }
    }

    /** 驗證開啟時開團已經不存在就要求關閉 */
    @Test
    fun results_開團已不存在_要求關閉() = testForm {
        // Given
        edits.campaigns = emptyList()

        // When
        send(FormStarted)
        receive(FormCampaignMissing)

        // Then
        expectOutputs(CampaignEditFormOutput.CloseRequested)
    }

    /** 驗證名稱只有空白時不寫入 */
    @Test
    fun send_名稱只有空白_不寫入() = testForm(campaignId = null) {
        // Given
        send(FormStarted)
        send(CampaignEditFormIntent.NameChanged("   ")) { copy(draft = newDraft.copy(name = "   ")) }

        // When
        send(CampaignEditFormIntent.SaveTapped)
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(emptyList(), edits.calls)
    }

    // spectra-scenario: campaign-management / Create a campaign
    // spectra-scenario: shared-presentation-store / A parent request is handled once
    /** 驗證新增時寫入後要求一個提醒並送出已儲存，寫入中再送出或關閉都沒有作用 */
    @Test
    fun send_新增儲存_寫入一次並要求一個提醒() = testForm(campaignId = null) {
        // Given
        reminderEdits.campaigns = listOf(newCampaign("B團"))
        send(FormStarted)
        val draft = newDraft.copy(name = "B團", wantsReminder = true)
        send(CampaignEditFormIntent.NameChanged("B團")) { copy(draft = newDraft.copy(name = "B團")) }
        send(CampaignEditFormIntent.ReminderToggled(true)) { copy(draft = draft) }

        // When
        send(CampaignEditFormIntent.SaveTapped) { copy(isSaving = true) }
        send(CampaignEditFormIntent.SaveTapped)
        send(CampaignEditFormIntent.CloseRequested)
        send(CampaignEditFormIntent.NameChanged("C團"))

        // Then
        val saved = newCampaign("B團")
        receive(FormSaveSucceeded(saved, previousName = null))
        expectOutputs(CampaignEditFormOutput.Saved)
        assertEquals(listOf(listOf<Any?>("saveCampaign", saved, null)), edits.writes)
        testScope.testScheduler.runCurrent()
        assertEquals(listOf(CalendarReminder("new-id", "B團", millis("2026-05-12T00:00:00"), 540)), scheduler.added)
        assertEquals(emptyList(), scheduler.removed)
    }

    /** 驗證改名時改用改名寫入，通知改名，沒有提醒時不要求提醒 */
    @Test
    fun send_改名_改用改名寫入並通知改名() = testForm {
        // Given
        loadCampaign(draft = plainDraft, link = null)
        send(CampaignEditFormIntent.NameChanged(" B團 ")) { copy(draft = plainDraft.copy(name = " B團 ")) }

        // When
        send(CampaignEditFormIntent.SaveTapped) { copy(isSaving = true) }

        // Then
        val renamed = campaign.copy(name = "B團")
        receive(FormSaveSucceeded(renamed, previousName = "A團"))
        expectOutputs(CampaignEditFormOutput.CampaignRenamed("A團", "B團"), CampaignEditFormOutput.Saved)
        assertEquals(listOf(listOf<Any?>("renameCampaign", renamed, campaign)), edits.writes)
        testScope.testScheduler.runCurrent()
        assertEquals(emptyList(), reminderEdits.calls)
    }

    /** 驗證有提醒的開團改名時，以新名稱重建一次提醒 */
    @Test
    fun send_有提醒時改名_以新名稱重建提醒() = testForm {
        // Given
        loadCampaign()
        reminderEdits.reminderLinks[campaign.id] = oldLink
        reminderEdits.campaigns = listOf(campaign.copy(name = "B團"))
        send(CampaignEditFormIntent.NameChanged("B團")) { copy(draft = editDraft.copy(name = "B團")) }

        // When
        send(CampaignEditFormIntent.SaveTapped) { copy(isSaving = true) }

        // Then
        receive(FormSaveSucceeded(campaign.copy(name = "B團"), previousName = "A團"))
        expectOutputs(CampaignEditFormOutput.CampaignRenamed("A團", "B團"), CampaignEditFormOutput.Saved)
        testScope.testScheduler.runCurrent()
        assertEquals(listOf(campaign.id to "B團"), scheduler.added.map { it.campaignId to it.campaignName })
        assertEquals(listOf("event-old"), scheduler.removed)
    }

    /** 驗證有提醒的開團改了提醒時間時，以新時間重建一次提醒 */
    @Test
    fun send_修改提醒時間_以新時間重建提醒() = testForm {
        // Given
        loadCampaign()
        reminderEdits.reminderLinks[campaign.id] = oldLink
        val time = millis("2026-05-18T08:00:00")
        send(CampaignEditFormIntent.ReminderTimeChanged(time)) {
            copy(draft = editDraft.copy(reminderEpochMillis = time))
        }

        // When
        send(CampaignEditFormIntent.SaveTapped) { copy(isSaving = true) }

        // Then
        receive(FormSaveSucceeded(campaign, previousName = "A團"))
        expectOutputs(CampaignEditFormOutput.Saved)
        testScope.testScheduler.runCurrent()
        assertEquals(listOf(CalendarReminder(campaign.id, "A團", millis("2026-05-18T00:00:00"), 480)), scheduler.added)
        assertEquals(listOf("event-old"), scheduler.removed)
    }

    // spectra-scenario: campaign-calendar-reminder / Clearing intent removes an existing reminder on save
    /** 驗證有提醒的開團關閉提醒後儲存，移除這個開團的提醒 */
    @Test
    fun send_關閉提醒後儲存_移除提醒() = testForm {
        // Given
        loadCampaign()
        reminderEdits.reminderLinks[campaign.id] = oldLink
        send(CampaignEditFormIntent.ReminderToggled(false)) { copy(draft = editDraft.copy(wantsReminder = false)) }

        // When
        send(CampaignEditFormIntent.SaveTapped) { copy(isSaving = true) }

        // Then
        receive(FormSaveSucceeded(campaign, previousName = "A團"))
        expectOutputs(CampaignEditFormOutput.Saved)
        testScope.testScheduler.runCurrent()
        assertEquals(emptyList(), scheduler.added)
        assertEquals(listOf("event-old"), scheduler.removed)
        assertEquals(listOf(campaign.id), scheduler.removedCampaignIds)
        assertEquals(emptyMap(), reminderEdits.reminderLinks)
    }

    /** 驗證編輯已結團的開團時保留結團日期，備註去掉頭尾空白 */
    @Test
    fun send_編輯已結團的開團_保留結團日期() = testForm {
        // Given
        val settled = campaign.copy(settledDate = taipeiTime("2026-05-10T12:00:00"))
        edits.campaigns = listOf(settled)
        linkSource.succeed(emptyMap())
        send(FormStarted)
        receive(FormLoaded(settled, plainDraft, hasReminder = false)) {
            copy(
                phase = CampaignFormPhase.READY,
                draft = plainDraft,
                inputs = CampaignFormInputs(settled, plainDraft, false),
            )
        }
        send(CampaignEditFormIntent.NotesChanged(" 新備註\n")) { copy(draft = plainDraft.copy(notes = " 新備註\n")) }

        // When
        send(CampaignEditFormIntent.SaveTapped) { copy(isSaving = true) }

        // Then
        val saved = settled.copy(notes = "新備註")
        receive(FormSaveSucceeded(saved, previousName = "A團"))
        expectOutputs(CampaignEditFormOutput.Saved)
        assertEquals(listOf(listOf<Any?>("saveCampaign", saved, settled)), edits.writes)
    }

    // spectra-scenario: campaign-management / Duplicate name is rejected before any write
    // spectra-scenario: campaign-write-ordering / Duplicate name never reaches persistence
    /** 驗證資料庫回報名稱和其他開團重複時留在表單，也不要求建立提醒，只有修改名稱才清除提示 */
    @Test
    fun send_名稱重複_留在表單且改名才清除提示() = testForm(campaignId = null) {
        // Given
        edits.saveResult = PersistenceResult.Success(CampaignSaveOutcome.NameTaken)
        send(FormStarted)
        send(CampaignEditFormIntent.NameChanged(" A團 ")) { copy(draft = newDraft.copy(name = " A團 ")) }

        // When
        send(CampaignEditFormIntent.SaveTapped) { copy(isSaving = true) }
        receive(FormNameRejected) { copy(isSaving = false, isNameTaken = true) }

        // Then
        assertEquals(listOf("saveCampaign"), edits.calls.map { it.first() })
        send(CampaignEditFormIntent.NotesChanged("新備註")) { copy(draft = draft.copy(notes = "新備註")) }
        send(CampaignEditFormIntent.ReminderToggled(true)) { copy(draft = draft.copy(wantsReminder = true)) }
        send(CampaignEditFormIntent.OpenDateChanged(millis("2026-05-02T00:00:00"))) {
            copy(draft = draft.copy(openDateEpochMillis = millis("2026-05-02T00:00:00")))
        }
        send(CampaignEditFormIntent.CloseDateChanged(millis("2026-06-01T00:00:00"))) {
            copy(draft = draft.copy(closeDateEpochMillis = millis("2026-06-01T00:00:00")))
        }
        send(CampaignEditFormIntent.NameChanged("B團")) {
            copy(draft = draft.copy(name = "B團"), isNameTaken = false)
        }
    }

    // spectra-scenario: campaign-management / Editing a campaign keeps its own name
    // spectra-scenario: campaign-management / Pre-existing duplicates remain usable
    /** 驗證保留原本名稱時，即使另有同名開團仍可儲存 */
    @Test
    fun send_保留原名且另有同名開團_仍可儲存() = testForm {
        // Given
        edits.campaigns = listOf(campaign, campaign.copy(id = "other"))
        loadCampaign(draft = plainDraft, link = null)
        send(CampaignEditFormIntent.NotesChanged("新備註")) { copy(draft = plainDraft.copy(notes = "新備註")) }

        // When
        send(CampaignEditFormIntent.SaveTapped) { copy(isSaving = true) }

        // Then
        receive(FormSaveSucceeded(campaign.copy(notes = "新備註"), previousName = "A團"))
        expectOutputs(CampaignEditFormOutput.Saved)
    }

    // spectra-scenario: campaign-write-ordering / A failed save keeps the form open
    /** 驗證寫入失敗時保留輸入並可以再送出，不要求提醒 */
    @Test
    fun send_寫入失敗_保留輸入() = testForm {
        // Given
        edits.saveResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        loadCampaign()
        val draft = editDraft.copy(status = CampaignStatus.CLOSED)
        send(CampaignEditFormIntent.StatusSelected(CampaignStatus.CLOSED)) { copy(draft = draft) }

        // When
        send(CampaignEditFormIntent.SaveTapped) { copy(isSaving = true) }

        // Then
        receive(FormSaveFailed) { copy(isSaving = false, problem = CampaignFormProblem.SAVE_FAILED) }
        send(CampaignEditFormIntent.SaveTapped) { copy(isSaving = true, problem = null) }
        receive(FormSaveFailed) { copy(isSaving = false, problem = CampaignFormProblem.SAVE_FAILED) }
        testScope.testScheduler.runCurrent()
        assertEquals(emptyList(), reminderEdits.calls)
    }

    /** 驗證在別處改過時保留輸入且不能再送出，載入最新內容後換成最新的值 */
    @Test
    fun send_在別處改過_保留輸入並可載入最新內容() = testForm {
        // Given
        val latest = campaign.copy(notes = "別處的備註")
        edits.saveResult = PersistenceResult.Success(CampaignSaveOutcome.Conflict(latest))
        loadCampaign(draft = plainDraft, link = null)
        send(CampaignEditFormIntent.NotesChanged("我的備註")) { copy(draft = plainDraft.copy(notes = "我的備註")) }
        send(CampaignEditFormIntent.SaveTapped) { copy(isSaving = true) }
        receive(FormSaveConflicted(isRemoved = false)) {
            copy(isSaving = false, problem = CampaignFormProblem.CHANGED_ELSEWHERE)
        }
        send(CampaignEditFormIntent.SaveTapped)

        // When
        edits.campaigns = listOf(latest)
        send(CampaignEditFormIntent.LatestContentRequested) { copy(phase = CampaignFormPhase.LOADING) }

        // Then
        val latestDraft = plainDraft.copy(notes = "別處的備註")
        receive(FormLoaded(latest, latestDraft, hasReminder = false)) {
            copy(
                phase = CampaignFormPhase.READY,
                draft = latestDraft,
                problem = null,
                inputs = CampaignFormInputs(latest, latestDraft, false),
            )
        }
    }

    /** 驗證在別處刪除時只能關閉 */
    @Test
    fun send_在別處刪除_只能關閉() = testForm {
        // Given
        edits.saveResult = PersistenceResult.Success(CampaignSaveOutcome.Conflict(current = null))
        loadCampaign(draft = plainDraft, link = null)
        send(CampaignEditFormIntent.NotesChanged("我的備註")) { copy(draft = plainDraft.copy(notes = "我的備註")) }
        send(CampaignEditFormIntent.SaveTapped) { copy(isSaving = true) }
        receive(FormSaveConflicted(isRemoved = true)) {
            copy(isSaving = false, problem = CampaignFormProblem.REMOVED_ELSEWHERE)
        }

        // When
        send(CampaignEditFormIntent.SaveTapped)
        send(CampaignEditFormIntent.LatestContentRequested)
        send(CampaignEditFormIntent.CloseRequested) { copy(isDiscardConfirmationPresented = true) }
        send(CampaignEditFormIntent.DiscardConfirmed) { copy(isDiscardConfirmationPresented = false) }

        // Then
        expectOutputs(CampaignEditFormOutput.CloseRequested)
    }

    /** 驗證載入最新內容失敗時保留輸入，可以再試；再試時開團已刪除則只能關閉 */
    @Test
    fun send_載入最新內容失敗_顯示原因並可再試() = testForm {
        // Given
        edits.saveResult = PersistenceResult.Success(CampaignSaveOutcome.Conflict(campaign))
        loadCampaign(draft = plainDraft, link = null)
        send(CampaignEditFormIntent.SaveTapped) { copy(isSaving = true) }
        receive(FormSaveConflicted(isRemoved = false)) {
            copy(isSaving = false, problem = CampaignFormProblem.CHANGED_ELSEWHERE)
        }
        edits.readResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)

        // When
        send(CampaignEditFormIntent.LatestContentRequested) { copy(phase = CampaignFormPhase.LOADING) }
        receive(FormReloadFailed) {
            copy(phase = CampaignFormPhase.READY, problem = CampaignFormProblem.RELOAD_FAILED)
        }
        expectFault(StoreFaultKind.LOAD_FAILED)

        // Then
        edits.readResult = null
        edits.campaigns = emptyList()
        send(CampaignEditFormIntent.LatestContentRequested) { copy(phase = CampaignFormPhase.LOADING) }
        receive(FormReloadedMissing) {
            copy(phase = CampaignFormPhase.READY, problem = CampaignFormProblem.REMOVED_ELSEWHERE)
        }
    }

    /** 驗證沒有修改時直接關閉，有修改時先詢問，改回原值視為沒有修改 */
    @Test
    fun send_關閉表單_只有修改過才詢問() = testForm {
        // Given
        loadCampaign()

        // When / Then
        send(CampaignEditFormIntent.CloseRequested)
        expectOutputs(CampaignEditFormOutput.CloseRequested)
        send(CampaignEditFormIntent.NotesChanged("改")) { copy(draft = editDraft.copy(notes = "改")) }
        send(CampaignEditFormIntent.CloseRequested) { copy(isDiscardConfirmationPresented = true) }
        send(CampaignEditFormIntent.DiscardCancelled) { copy(isDiscardConfirmationPresented = false) }
        send(CampaignEditFormIntent.NotesChanged("備註")) { copy(draft = editDraft) }
        send(CampaignEditFormIntent.CloseRequested)
        expectOutputs(CampaignEditFormOutput.CloseRequested)
    }

    // spectra-scenario: campaign-calendar-reminder / Canceling the form makes no calendar change
    // spectra-scenario: campaign-calendar-reminder / Chosen timestamp is draft state until save
    /** 驗證調整提醒後捨棄表單，不寫入也不要求提醒 */
    @Test
    fun send_調整提醒後捨棄_不要求提醒() = testForm {
        // Given
        loadCampaign()
        val time = millis("2026-05-18T08:00:00")
        send(CampaignEditFormIntent.ReminderTimeChanged(time)) {
            copy(draft = editDraft.copy(reminderEpochMillis = time))
        }

        // When
        send(CampaignEditFormIntent.CloseRequested) { copy(isDiscardConfirmationPresented = true) }
        send(CampaignEditFormIntent.DiscardConfirmed) { copy(isDiscardConfirmationPresented = false) }

        // Then
        expectOutputs(CampaignEditFormOutput.CloseRequested)
        testScope.testScheduler.runCurrent()
        assertEquals(listOf("fetchCurrentCampaigns"), edits.calls.map { it.first() })
        assertEquals(emptyList(), reminderEdits.calls)
    }

    /** 驗證送出後同一輪關閉，仍寫入一次 */
    @Test
    fun close_送出後同一輪關閉_仍寫入一次() = runTest {
        // Given
        val store = openNewForm()

        // When
        store.send(CampaignEditFormIntent.SaveTapped)
        store.send(CampaignEditFormIntent.SaveTapped)
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1, edits.writes.size)
    }

    // spectra-scenario: campaign-calendar-reminder / The form closes while the campaign is being saved
    /** 驗證送出後同一輪關閉，寫入成功後仍要求一個提醒 */
    @Test
    fun close_送出後同一輪關閉_仍要求提醒() = runTest {
        // Given
        reminderEdits.campaigns = listOf(newCampaign("B團"))
        val store = openNewForm()
        store.send(CampaignEditFormIntent.ReminderToggled(true))

        // When
        store.send(CampaignEditFormIntent.SaveTapped)
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf("new-id" to "B團"), scheduler.added.map { it.campaignId to it.campaignName })
        assertEquals("event-new", reminderEdits.reminderLinks["new-id"]?.eventIdentifier)
    }

    /** 驗證關閉後才知道寫入失敗、衝突或重名時，都告知使用者一次 */
    @Test
    fun close_寫入在關閉後失敗_告知使用者一次() = runTest {
        val failures = listOf<Pair<String, () -> Unit>>(
            "DatabaseUnavailable" to {
                edits.saveResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
            },
            "CampaignConflict" to {
                edits.saveResult = PersistenceResult.Success(CampaignSaveOutcome.Conflict(campaign))
            },
            "CampaignNameTaken" to { edits.saveResult = PersistenceResult.Success(CampaignSaveOutcome.NameTaken) },
        )
        for ((code, arrange) in failures) {
            // Given
            edits.saveResult = PersistenceResult.Success(CampaignSaveOutcome.Saved)
            arrange()
            val reporter = RecordingFaultReporter()
            val runtime = makeTestRuntime(reporter)
            val store = openNewForm(runtime)

            // When
            store.send(CampaignEditFormIntent.SaveTapped)
            store.close()
            testScheduler.runCurrent()

            // Then
            assertEquals(1L, runtime.lateFailureCount.value)
            assertEquals(listOf("CampaignEditFormReducer：SAVE，$code"), reporter.faults.map { it.detail })
        }
    }

    /**
     * 建立已經填好名稱 B團 的新增表單 Store
     *
     * @param runtime 執行環境
     * @return 新的 Store
     */
    private fun TestScope.openNewForm(
        runtime: StoreRuntime = makeTestRuntime(),
    ): Store<CampaignEditFormState, CampaignEditFormIntent, CampaignEditFormOutput> = makeCampaignEditFormStore(
        runtime = runtime,
        windowId = TEST_WINDOW,
        campaignId = null,
        edits = edits,
        reminderLinks = linkSource,
        reminderQueue = makeReminderQueue(reminderEdits, scheduler, runtime),
        clock = clock,
        calendarSource = calendarSource,
        idGenerator = IdGenerator { "new-id" },
    ).also {
        testScheduler.runCurrent()
        it.send(CampaignEditFormIntent.NameChanged("B團"))
    }

    /**
     * 受測的 reducer
     *
     * @param campaignId 要編輯的開團；新增時為 `null`
     * @return 新的 reducer
     */
    private fun TestScope.makeReducer(campaignId: String?): CampaignEditFormReducer = CampaignEditFormReducer(
        windowId = TEST_WINDOW,
        campaignId = campaignId,
        edits = edits,
        reminderLinks = linkSource,
        reminderQueue = makeReminderQueue(reminderEdits, scheduler),
        clock = clock,
        calendarSource = calendarSource,
        idGenerator = IdGenerator { "new-id" },
    )

    /**
     * 以 `StoreTester` 執行表單測試
     *
     * @param campaignId 要編輯的開團；預設是 [campaign]
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testForm(campaignId: String? = campaign.id, body: suspend FormTester.() -> Unit): TestResult =
        testStore(makeReducer = { makeReducer(campaignId) }, body = body)

    /**
     * 開始讀取並說明讀到 [campaign] 的狀態變化
     *
     * @param draft 預期的表單內容
     * @param link [campaign] 的提醒；沒有時為 `null`
     */
    private fun FormTester.loadCampaign(
        draft: CampaignDraft = editDraft,
        link: CampaignReminderLink? = oldLink,
    ) {
        linkSource.succeed(if (link == null) emptyMap() else mapOf(link.campaignId to link))
        send(FormStarted)
        receive(FormLoaded(campaign, draft, hasReminder = link != null)) {
            copy(
                phase = CampaignFormPhase.READY,
                draft = draft,
                inputs = CampaignFormInputs(campaign, draft, link != null),
            )
        }
    }

    /**
     * 新增表單按下儲存時寫入的開團
     *
     * @param name 開團名稱
     * @return 日期是現在的新開團
     */
    private fun newCampaign(name: String): Campaign = Campaign(
        id = "new-id",
        name = name,
        openDate = clock.instant,
        closeDate = clock.instant,
        status = CampaignStatus.ONGOING,
        settledDate = null,
        notes = "",
    )

    /**
     * 台北時間的毫秒
     *
     * @param localDateTime 不含時差的時間
     * @return Unix 毫秒
     */
    private fun millis(localDateTime: String): Long = taipeiTime(localDateTime).toEpochMilliseconds()
}
