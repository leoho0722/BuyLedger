package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.CalendarReminder
import com.leoho.buyledger.shared.capabilities.CalendarReminderCreation
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.data.CampaignRemoval
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.presentation.statistics.AdjustableCalendarSource
import com.leoho.buyledger.shared.presentation.statistics.makeCampaign
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試開團提醒的決定、建立、重建、移除與刪除 */
class CampaignReminderReconcilerTest {

    /** 台北時區的日曆 */
    private val calendar = checkNotNull(LedgerCalendar.from("Asia/Taipei", 1))

    /** 要提醒的時間，台北 2026-05-20 09:30 */
    private val reminderTime = taipeiTime("2026-05-20T09:30:00")

    /** 記下呼叫的寫入替身 */
    private val edits = MockCampaignEdits()

    /** 和寫入共用呼叫紀錄的行事曆 */
    private val scheduler = MockCalendarReminderScheduler(edits.calls)

    /** 受測物件 */
    private val reconciler = CampaignReminderReconciler(edits, scheduler, CampaignTurns())

    /** 要提醒的開團，沒有改名 */
    private val request = makeRequest()

    /** 驗證提醒意圖、原有提醒、改名與改時間的組合各自得到預期動作 */
    @Test
    fun reminderAction_提醒意圖與既有內容組合_回傳預期動作() {
        // Given
        val link = CampaignReminderLink("a-id", "event-old", reminderTime)

        // When / Then
        assertEquals(CampaignReminderAction.CREATE, reminderAction(request, null))
        assertEquals(CampaignReminderAction.NONE, reminderAction(request.copy(wantsReminder = false), null))
        assertEquals(CampaignReminderAction.REMOVE, reminderAction(request.copy(wantsReminder = false), link))
        assertEquals(CampaignReminderAction.NONE, reminderAction(request, link))
        assertEquals(CampaignReminderAction.NONE, reminderAction(request.copy(previousName = null), link))
        assertEquals(CampaignReminderAction.REBUILD, reminderAction(request.copy(previousName = "舊名"), link))
        assertEquals(
            CampaignReminderAction.REBUILD,
            reminderAction(request.copy(reminderEpochMillis = request.reminderEpochMillis + 60_000), link),
        )
    }

    // spectra-scenario: campaign-calendar-reminder / All-day event on the chosen date with alert at the chosen time
    /** 驗證以曆法時區的當天零點與分鐘數建立屬於這個開團的事件，再保存識別碼 */
    @Test
    fun create_建立成功_以當地日期與分鐘數建立並保存識別碼() = runTest {
        // Given / When
        val outcome = reconciler.create(request, previousEventIdentifier = null, calendar = calendar)

        // Then
        val link = CampaignReminderLink("a-id", "event-new", reminderTime)
        assertEquals(CampaignReminderOutcome(change = CampaignReminderChange.ADDED), outcome)
        assertEquals(
            listOf(CalendarReminder("a-id", "A團", taipeiTime("2026-05-20T00:00:00").toEpochMilliseconds(), 570)),
            scheduler.added,
        )
        assertEquals(listOf<Any?>("saveReminderLink", link), edits.calls.last())
    }

    // spectra-scenario: campaign-calendar-reminder / Link persistence failure reports a creation failure
    /** 驗證識別碼沒有保存成功時移除剛建立的事件，舊事件保持不變 */
    @Test
    fun create_識別碼保存失敗_移除剛建立的事件並回報建立失敗() = runTest {
        // Given
        edits.linkResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)

        // When
        val outcome = reconciler.create(request, previousEventIdentifier = "event-old", calendar = calendar)

        // Then
        assertEquals(CampaignNotice.REMINDER_CREATION_FAILED, outcome.notice)
        assertEquals("DatabaseUnavailable", outcome.failureCode)
        assertEquals(listOf("event-new"), scheduler.removed)
        assertEquals(listOf("a-id"), scheduler.removedCampaignIds)
    }

    /** 驗證建立事件途中開團被刪除時移除剛建立的事件，移除成功時不打擾使用者，失敗時才回報 */
    @Test
    fun create_途中開團被刪除_移除剛建立的事件() = runTest {
        val cases = listOf(true to null, false to CampaignNotice.REMINDER_REMOVAL_AFTER_DELETE_FAILED)
        for ((isRemovalSuccessful, notice) in cases) {
            // Given
            edits.isCampaignMissing = true
            scheduler.isRemovalSuccessful = isRemovalSuccessful
            scheduler.removed.clear()

            // When
            val outcome = reconciler.create(request, previousEventIdentifier = "event-old", calendar = calendar)

            // Then
            assertEquals(CampaignReminderOutcome(notice = notice), outcome)
            assertEquals(listOf("event-new"), scheduler.removed)
            assertEquals(emptyMap(), edits.reminderLinks)
        }
    }

    /** 驗證重建時新識別碼保存之後才移除同一個開團的舊事件 */
    @Test
    fun create_重建_新識別碼保存後才移除舊事件() = runTest {
        // Given / When
        val outcome = reconciler.create(request, previousEventIdentifier = "event-old", calendar = calendar)

        // Then
        assertEquals(CampaignReminderOutcome(change = CampaignReminderChange.UPDATED), outcome)
        assertEquals(listOf("addReminder", "saveReminderLink", "removeReminder"), edits.calls.map { it.first() })
        assertEquals(listOf("event-old"), scheduler.removed)
        assertEquals(listOf("a-id"), scheduler.removedCampaignIds)
    }

    // spectra-scenario: campaign-calendar-reminder / Interrupted rebuild leaves a resolvable link
    /** 驗證重建後舊事件移除失敗時保留指向新事件的識別碼並回報 */
    @Test
    fun create_重建後移除舊事件失敗_保留新識別碼並回報() = runTest {
        // Given
        scheduler.isRemovalSuccessful = false

        // When
        val outcome = reconciler.create(request, previousEventIdentifier = "event-old", calendar = calendar)

        // Then
        assertEquals(CampaignReminderOutcome(CampaignNotice.OLD_REMINDER_REMOVAL_FAILED), outcome)
        assertEquals("event-new", edits.reminderLinks["a-id"]?.eventIdentifier)
    }

    /** 驗證沒有可寫入的行事曆與建立失敗各自回報，都不保存識別碼 */
    @Test
    fun create_事件沒有建立_回報原因且不保存() = runTest {
        val cases = listOf(
            CalendarReminderCreation.NoWritableCalendar to CampaignNotice.CALENDAR_UNAVAILABLE,
            CalendarReminderCreation.Failed to CampaignNotice.REMINDER_CREATION_FAILED,
        )
        for ((creation, notice) in cases) {
            // Given
            edits.calls.clear()
            scheduler.creation = creation

            // When
            val outcome = reconciler.create(request, previousEventIdentifier = "event-old", calendar = calendar)

            // Then
            assertEquals(CampaignReminderOutcome(notice = notice), outcome)
            assertEquals(listOf<Any?>("addReminder"), edits.calls.map { it.first() })
        }
    }

    // spectra-scenario: campaign-calendar-reminder / The event is already gone when the reminder is removed
    /** 驗證事件已經移除或原本就不在時清除識別碼，並回報提醒已移除 */
    @Test
    fun remove_事件已經不在_清除識別碼並回報已移除() = runTest {
        // Given
        scheduler.isRemovalSuccessful = true

        // When
        val outcome = reconciler.remove("a-id", "event-old")

        // Then
        assertEquals(CampaignReminderOutcome(change = CampaignReminderChange.REMOVED), outcome)
        assertEquals(listOf<Any?>("removeReminderLink", "a-id"), edits.calls.last())
    }

    // spectra-scenario: campaign-calendar-reminder / Reminder removal without calendar access tells the user
    /** 驗證移除提醒時事件移除失敗仍清除識別碼，並告知使用者 */
    @Test
    fun remove_事件移除失敗_仍清除識別碼並告知() = runTest {
        // Given
        scheduler.isRemovalSuccessful = false

        // When
        val outcome = reconciler.remove("a-id", "event-old")

        // Then
        assertEquals(CampaignReminderOutcome(CampaignNotice.REMINDER_EVENT_REMOVAL_FAILED), outcome)
        assertEquals(listOf<Any?>("removeReminderLink", "a-id"), edits.calls.last())
        assertEquals(listOf("event-old"), scheduler.removed)
        assertEquals(listOf("a-id"), scheduler.removedCampaignIds)
    }

    /** 驗證識別碼清除失敗時保留提醒並回報 */
    @Test
    fun remove_識別碼清除失敗_保留提醒並回報() = runTest {
        // Given
        edits.linkResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)

        // When
        val outcome = reconciler.remove("a-id", "event-old")

        // Then
        assertEquals(
            CampaignReminderOutcome(CampaignNotice.REMINDER_LINK_REMOVAL_FAILED, "DatabaseUnavailable"),
            outcome,
        )
    }

    /** 驗證刪除成功後才以被刪除的開團移除回傳的事件，移除失敗時照實回報 */
    @Test
    fun deleteCampaign_有提醒_刪除後移除事件() = runTest {
        // Given
        edits.removeResult = PersistenceResult.Success(CampaignRemoval("A團", "event-old"))
        scheduler.isRemovalSuccessful = false

        // When
        val deletion = reconciler.deleteCampaign("a-id")

        // Then
        assertEquals(CampaignDeletion.Removed("A團", isEventRemoved = false), deletion)
        assertEquals(listOf("removeCampaign", "removeReminder"), edits.calls.map { it.first() })
        assertEquals(listOf("event-old"), scheduler.removed)
        assertEquals(listOf("a-id"), scheduler.removedCampaignIds)
    }

    /** 驗證別處已經先刪除開團時沒有名稱，也不移除任何事件 */
    @Test
    fun deleteCampaign_別處已刪除_沒有名稱也不移除事件() = runTest {
        // Given
        edits.removeResult = PersistenceResult.Success(null)

        // When
        val deletion = reconciler.deleteCampaign("a-id")

        // Then
        assertEquals(CampaignDeletion.Removed(name = null, isEventRemoved = true), deletion)
        assertEquals(emptyList(), scheduler.removed)
    }

    /** 驗證刪除沒有寫入成功時不移除任何事件 */
    @Test
    fun deleteCampaign_寫入失敗_不移除事件() = runTest {
        // Given
        edits.removeResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)

        // When
        val deletion = reconciler.deleteCampaign("a-id")

        // Then
        assertEquals(CampaignDeletion.Failed("DatabaseUnavailable"), deletion)
        assertEquals(emptyList(), scheduler.removed)
    }

    /** 驗證輪到時讀不到目前的提醒，回報建立失敗且不建立事件 */
    @Test
    fun reconcile_讀不到目前的提醒_回報建立失敗且不建立事件() = runTest {
        // Given
        edits.campaigns = listOf(makeCampaign("A團").copy(id = "a-id"))
        edits.linkReadFailure = PersistenceFailure.DatabaseUnavailable

        // When
        val outcome = reconciler.reconcile(request, AdjustableCalendarSource())

        // Then
        assertEquals(
            CampaignReminderOutcome(CampaignNotice.REMINDER_CREATION_FAILED, "DatabaseUnavailable"),
            outcome,
        )
        assertEquals(emptyList(), scheduler.added)
    }

    /** 驗證還沒詢問過權限、但已經有相同的提醒時不詢問使用者 */
    @Test
    fun reconcile_不需要建立事件且還沒詢問過權限_不詢問() = runTest {
        // Given
        edits.campaigns = listOf(makeCampaign("A團").copy(id = "a-id"))
        edits.reminderLinks["a-id"] = CampaignReminderLink("a-id", "event-old", reminderTime)
        scheduler.isAccessUndetermined = true

        // When
        val outcome = reconciler.reconcile(request, AdjustableCalendarSource())

        // Then
        assertEquals(CampaignReminderOutcome(), outcome)
        assertEquals(0, scheduler.accessRequestCount)
        assertEquals(emptyList(), edits.writes)
    }

    /**
     * 開團 A團 要提醒的要求
     *
     * @return 沒有改名的要求
     */
    private fun makeRequest(): CampaignReminderRequest = CampaignReminderRequest(
        campaignId = "a-id",
        campaignName = "A團",
        previousName = "A團",
        wantsReminder = true,
        reminderEpochMillis = reminderTime.toEpochMilliseconds(),
    )
}
