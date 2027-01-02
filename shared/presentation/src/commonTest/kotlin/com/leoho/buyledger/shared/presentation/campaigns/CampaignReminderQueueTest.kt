@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventBus
import com.leoho.buyledger.shared.capabilities.CalendarAccess
import com.leoho.buyledger.shared.capabilities.CalendarReminderCreation
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.presentation.MockLedgerQuerySource
import com.leoho.buyledger.shared.presentation.RecordingFaultReporter
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.statistics.AdjustableCalendarSource
import com.leoho.buyledger.shared.presentation.statistics.AdjustableClock
import com.leoho.buyledger.shared.presentation.statistics.ControlledEnvironmentEvents
import com.leoho.buyledger.shared.presentation.statistics.makeCampaign
import com.leoho.buyledger.shared.presentation.statistics.publishLedger
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 開團清單的 Store */
private typealias ListStore = Store<CampaignListState, CampaignListIntent, CampaignListOutput>

/** 測試 [CampaignReminderQueue]：同一個開團的提醒與刪除依序處理，結果由清單各告知一次 */
class CampaignReminderQueueTest {

    /** 要提醒的開團 */
    private val campaign = makeCampaign("A團")

    /** 另一個開團 */
    private val other = makeCampaign("B團")

    /** 由測試送出結果的訂單查詢 */
    private val orderSource = MockLedgerQuerySource<List<LedgerOrder>>()

    /** 由測試送出結果的開團查詢 */
    private val campaignSource = MockLedgerQuerySource<List<Campaign>>()

    /** 兩個視窗共用的開團與提醒寫入替身 */
    private val edits = MockCampaignEdits(listOf(campaign, other))

    /** 和寫入共用呼叫紀錄的行事曆 */
    private val scheduler = MockCalendarReminderScheduler(edits.calls)

    /** 自動停止收單的評估紀錄 */
    private val schedule = CampaignAutoCloseSchedule()

    /** 記下回報的錯誤 */
    private val reporter = RecordingFaultReporter()

    /** 執行提醒寫入的環境，由 [testQueue] 建立 */
    private lateinit var runtime: StoreRuntime

    /** 兩個視窗共用的受測物件，由 [testQueue] 建立 */
    private lateinit var queue: CampaignReminderQueue

    // spectra-scenario: campaign-calendar-reminder / Two windows save the same campaign with a reminder
    /** 驗證兩個視窗先後要求同一個開團的提醒時只建立一個事件，第二個要求看得到第一個存下的提醒 */
    @Test
    fun request_兩個視窗要求同一開團_只建立一個事件() = testQueue {
        // Given
        val gate = holdWrites()

        // When
        queue.request(makeRequest(campaign), TEST_WINDOW)
        queue.request(makeRequest(campaign), OTHER_WINDOW)
        testScheduler.runCurrent()
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf("addReminder", "saveReminderLink"), edits.writes.map { it.first() })
        assertEquals("event-new", edits.reminderLinks[campaign.id]?.eventIdentifier)
        assertEquals(0, queue.activeCampaignCount)
    }

    /** 驗證另一個視窗改了提醒時間時，依先存下的提醒重建，只留下新的事件 */
    @Test
    fun request_另一個視窗改了時間_依先存下的提醒重建() = testQueue {
        // Given
        val gate = holdWrites()
        queue.request(makeRequest(campaign), TEST_WINDOW)
        testScheduler.runCurrent()

        // When
        queue.request(makeRequest(campaign, "2026-05-18T09:00:00"), OTHER_WINDOW)
        testScheduler.runCurrent()
        scheduler.creation = CalendarReminderCreation.Created("event-later")
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf("event-new"), scheduler.removed)
        assertEquals("event-later", edits.reminderLinks[campaign.id]?.eventIdentifier)
    }

    // spectra-scenario: campaign-calendar-reminder / Different campaigns do not wait for each other
    /** 驗證一個開團的事件還在建立時，另一個開團的事件照常建立完成 */
    @Test
    fun request_另一個開團還在建立_照常建立() = testQueue {
        // Given
        val gate = CompletableDeferred<Unit>()
        var isFirstWrite = true
        edits.beforeReturn = {
            if (isFirstWrite) {
                isFirstWrite = false
                gate.await()
            }
        }
        queue.request(makeRequest(campaign), TEST_WINDOW)
        testScheduler.runCurrent()

        // When
        scheduler.creation = CalendarReminderCreation.Created("event-other")
        queue.request(makeRequest(other), TEST_WINDOW)
        testScheduler.runCurrent()

        // Then
        assertEquals("event-other", edits.reminderLinks[other.id]?.eventIdentifier)
        assertNull(edits.reminderLinks[campaign.id])
        gate.complete(Unit)
        testScheduler.runCurrent()
        assertEquals("event-new", edits.reminderLinks[campaign.id]?.eventIdentifier)
    }

    // spectra-scenario: campaign-calendar-reminder / The requesting screen closes while a request is waiting
    /** 驗證排隊中的要求所屬的視窗關閉後，輪到時照常執行 */
    @Test
    fun close_等待中的要求所屬視窗關閉_輪到時照常執行() = testQueue {
        // Given
        val closing = openList(OTHER_WINDOW)
        val gate = holdWrites()
        queue.request(makeRequest(campaign), TEST_WINDOW)
        testScheduler.runCurrent()
        queue.request(makeRequest(campaign, "2026-05-18T09:00:00"), OTHER_WINDOW)
        testScheduler.runCurrent()

        // When
        closing.close()
        scheduler.creation = CalendarReminderCreation.Created("event-later")
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf("event-new"), scheduler.removed)
        assertEquals("event-later", edits.reminderLinks[campaign.id]?.eventIdentifier)
        assertEquals(0, queue.activeCampaignCount)
    }

    /** 驗證建立中收到移除提醒的要求時，建立完成後移除，不留下事件 */
    @Test
    fun request_建立中收到移除要求_建立後移除() = testQueue {
        // Given
        val gate = holdWrites()
        queue.request(makeRequest(campaign), TEST_WINDOW)
        testScheduler.runCurrent()

        // When
        queue.request(makeRequest(campaign).copy(wantsReminder = false), OTHER_WINDOW)
        testScheduler.runCurrent()
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(
            listOf("addReminder", "saveReminderLink", "removeReminder", "removeReminderLink"),
            edits.writes.map { it.first() },
        )
        assertEquals(listOf("event-new"), scheduler.removed)
        assertEquals(emptyMap<String, CampaignReminderLink>(), edits.reminderLinks)
    }

    // spectra-scenario: campaign-calendar-reminder / Deleting a campaign while its reminder is being created
    /** 驗證提醒正在建立時刪除開團，等建立完成後才刪除，並移除剛建立的事件 */
    @Test
    fun delete_提醒正在建立_建立後刪除且不留下事件() = testQueue {
        // Given
        val deleting = openList()
        val gate = holdWrites()
        queue.request(makeRequest(campaign), OTHER_WINDOW)
        testScheduler.runCurrent()

        // When
        confirmDeletion(deleting)
        assertEquals(listOf("addReminder", "saveReminderLink"), edits.writes.map { it.first() })
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(
            listOf("addReminder", "saveReminderLink", "removeCampaign", "removeReminder"),
            edits.writes.map { it.first() },
        )
        assertEquals(listOf("event-new"), scheduler.removed)
        assertEquals(emptyMap<String, CampaignReminderLink>(), edits.reminderLinks)
    }

    /** 驗證刪除中收到同一個開團的提醒要求時，刪除完成後不建立事件 */
    @Test
    fun delete_提醒要求排在刪除之後_不建立事件() = testQueue {
        // Given
        val deleting = openList()
        val gate = holdWrites()
        confirmDeletion(deleting)

        // When
        queue.request(makeRequest(campaign), OTHER_WINDOW)
        testScheduler.runCurrent()
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf("removeCampaign"), edits.writes.map { it.first() })
        assertEquals(emptyList(), scheduler.added)
    }

    /** 驗證權限詢問還沒回答時，另一個視窗的刪除不必等待，回答後也不為已刪除的開團建立事件 */
    @Test
    fun request_權限詢問中_另一個視窗的刪除不等待() = testQueue {
        // Given
        val deleting = openList()
        val answer = CompletableDeferred<Unit>()
        scheduler.isAccessUndetermined = true
        scheduler.beforeAccess = { answer.await() }
        queue.request(makeRequest(campaign), OTHER_WINDOW)
        testScheduler.runCurrent()

        // When
        confirmDeletion(deleting)
        assertEquals(listOf("removeCampaign"), edits.writes.map { it.first() })
        answer.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(1, scheduler.accessRequestCount)
        assertEquals(emptyList(), scheduler.added)
        assertEquals(0, queue.activeCampaignCount)
    }

    /** 驗證清單建立之前就有結果時保留到清單建立，告知一次後不再告知下一個清單 */
    @Test
    fun results_清單還沒建立_建立後告知一次() = testQueue {
        // Given
        scheduler.accessResult = CalendarAccess.DENIED
        queue.request(makeRequest(campaign), TEST_WINDOW)
        testScheduler.runCurrent()

        // When
        val list = openList()

        // Then
        assertEquals(CampaignNotice.CALENDAR_ACCESS_DENIED, list.state.value.notice)
        list.close()
        assertNull(openList().state.value.notice)
        // 使用者沒有允許不是寫入失敗
        assertEquals(emptyList(), reporter.faults.toList())
    }

    // spectra-scenario: campaign-calendar-reminder / The result is shown by the window that made the request
    /** 驗證兩個視窗都有清單時，結果只由提出要求的視窗告知一次 */
    @Test
    fun results_兩個視窗都有清單_只由要求的視窗告知() = testQueue {
        // Given
        val first = openList()
        val second = openList(OTHER_WINDOW)
        scheduler.accessResult = CalendarAccess.DENIED

        // When
        queue.request(makeRequest(campaign), OTHER_WINDOW)
        testScheduler.runCurrent()

        // Then
        assertEquals(CampaignNotice.CALENDAR_ACCESS_DENIED, second.state.value.notice)
        assertNull(first.state.value.notice)
        second.send(CampaignListIntent.NoticeDismissed)
        testScheduler.runCurrent()
        assertNull(second.state.value.notice)
        assertNull(first.state.value.notice)
    }

    /** 驗證提出要求的視窗在結果出來之前關閉時，由另一個視窗的清單告知 */
    @Test
    fun results_要求的視窗已關閉_由另一個視窗告知() = testQueue {
        // Given
        val remaining = openList()
        val closing = openList(OTHER_WINDOW)
        edits.reminderLinks[campaign.id] = oldLink()
        scheduler.isRemovalSuccessful = false
        val gate = holdWrites()
        queue.request(makeRequest(campaign), OTHER_WINDOW)
        testScheduler.runCurrent()

        // When
        closing.close()
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(CampaignNotice.OLD_REMINDER_REMOVAL_FAILED, remaining.state.value.notice)
        assertEquals(emptyList(), reporter.faults.toList())
    }

    /** 驗證沒有任何清單時才失敗的寫入留下紀錄，由下一個清單告知，不另外計入關閉後的失敗 */
    @Test
    fun results_清單關閉後才失敗_記錄並留給下一個清單() = testQueue {
        // Given
        val closing = openList()
        edits.reminderLinks[campaign.id] = oldLink()
        scheduler.isRemovalSuccessful = false
        val gate = holdWrites()
        queue.request(makeRequest(campaign), TEST_WINDOW)
        testScheduler.runCurrent()

        // When
        closing.close()
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf("addReminder", "saveReminderLink", "removeReminder"), edits.writes.map { it.first() })
        assertEquals(
            listOf(StoreFaultKind.LATE_COMMIT_FAILED to "CampaignReminderQueue：OLD_REMINDER_REMOVAL_FAILED"),
            reporter.faults.map { it.kind to it.detail },
        )
        assertEquals(CampaignNotice.OLD_REMINDER_REMOVAL_FAILED, openList().state.value.notice)
        assertEquals(0L, runtime.lateFailureCount.value)
    }

    // spectra-scenario: campaign-calendar-reminder / No campaign list exists when the result arrives
    /** 驗證事件建立之前視窗就關閉，建立失敗時由之後的清單告知一次 */
    @Test
    fun results_視窗關閉後才建立失敗_下一個清單告知一次() = testQueue {
        // Given
        val closing = openList()
        val gate = CompletableDeferred<Unit>()
        scheduler.beforeAccess = { gate.await() }
        scheduler.creation = CalendarReminderCreation.Failed
        queue.request(makeRequest(campaign), TEST_WINDOW)
        testScheduler.runCurrent()
        closing.close()
        testScheduler.runCurrent()
        assertEquals(emptyList(), scheduler.added)

        // When
        gate.complete(Unit)
        testScheduler.runCurrent()
        val next = openList()

        // Then
        assertEquals(1, scheduler.added.size)
        assertEquals(CampaignNotice.REMINDER_CREATION_FAILED, next.state.value.notice)
        next.close()
        assertNull(openList().state.value.notice)
    }

    // spectra-scenario: campaign-calendar-reminder / The confirmation is shown by the window that made the request
    /** 驗證提醒改好時只由提出要求的視窗短暫提示，不顯示說明也不留下錯誤紀錄 */
    @Test
    fun results_提醒建立成功_只由要求的視窗提示() = testQueue {
        // Given
        val first = openList()
        val second = openList(OTHER_WINDOW)

        // When
        queue.request(makeRequest(campaign), OTHER_WINDOW)
        testScheduler.runCurrent()

        // Then
        assertEquals(CampaignReminderFeedback(1, CampaignReminderChange.ADDED), second.state.value.reminderFeedback)
        assertNull(second.state.value.notice)
        assertNull(first.state.value.reminderFeedback)
        assertEquals(emptyList(), reporter.faults.toList())
    }

    // spectra-scenario: campaign-calendar-reminder / A confirmation that is no longer true is withdrawn
    /** 驗證從詳情或其他視窗刪除開團時，刪除完成就收回每個視窗的成功提示，不等清單重新讀到帳本 */
    @Test
    fun deleteCampaign_提示還沒顯示完_每個視窗都收回() = testQueue {
        // Given
        val first = openList()
        val second = openList(OTHER_WINDOW)
        queue.request(makeRequest(campaign), TEST_WINDOW)
        testScheduler.runCurrent()
        val feedback = first.state.value.reminderFeedback

        // When
        queue.deleteCampaign(campaign.id)
        testScheduler.runCurrent()

        // Then
        assertEquals(CampaignReminderFeedback(1, CampaignReminderChange.ADDED), feedback)
        assertNull(first.state.value.reminderFeedback)
        assertNull(second.state.value.reminderFeedback)
    }

    /** 驗證刪除失敗時開團與事件都還在，成功提示留著 */
    @Test
    fun deleteCampaign_刪除失敗_保留提示() = testQueue {
        // Given
        val list = openList()
        queue.request(makeRequest(campaign), TEST_WINDOW)
        testScheduler.runCurrent()
        edits.removeResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)

        // When
        queue.deleteCampaign(campaign.id)
        testScheduler.runCurrent()

        // Then
        assertEquals(CampaignReminderFeedback(1, CampaignReminderChange.ADDED), list.state.value.reminderFeedback)
    }

    /** 驗證另一個視窗又改了同一個開團的提醒而失敗時，這個視窗之前的成功提示收回 */
    @Test
    fun results_其他視窗之後的提醒失敗_收回之前的提示() = testQueue {
        // Given
        val first = openList()
        val second = openList(OTHER_WINDOW)
        queue.request(makeRequest(campaign), TEST_WINDOW)
        testScheduler.runCurrent()
        edits.beforeReturn = { error("write") }

        // When
        queue.request(makeRequest(campaign, "2026-05-20T09:00:00"), OTHER_WINDOW)
        testScheduler.runCurrent()

        // Then
        assertNull(first.state.value.reminderFeedback)
        assertNull(first.state.value.notice)
        assertEquals(CampaignNotice.REMINDER_CREATION_FAILED, second.state.value.notice)
    }

    /** 驗證沒有清單時提醒建立後開團又被刪除，之後的清單不再提示 */
    @Test
    fun deleteCampaign_還沒有清單_之後不提示() = testQueue {
        // Given
        queue.request(makeRequest(campaign), TEST_WINDOW)
        testScheduler.runCurrent()

        // When
        queue.deleteCampaign(campaign.id)
        testScheduler.runCurrent()

        // Then
        assertNull(openList().state.value.reminderFeedback)
    }

    /** 驗證沒有清單時完成的提醒留給下一個清單提示一次，成功不算關閉後的失敗 */
    @Test
    fun results_清單建立之前提醒已建立_建立後提示一次且不記錯誤() = testQueue {
        // Given
        queue.request(makeRequest(campaign), TEST_WINDOW)
        testScheduler.runCurrent()

        // When
        val list = openList()

        // Then
        assertEquals(
            CampaignReminderChange.ADDED,
            list.state.value.reminderFeedback
                ?.change,
        )
        list.close()
        assertNull(openList().state.value.reminderFeedback)
        assertEquals(emptyList(), reporter.faults.toList())
    }

    /** 驗證寫入丟出未預期的例外時回報錯誤，並告知建立失敗 */
    @Test
    fun results_寫入丟出例外_回報並告知建立失敗() = testQueue {
        // Given
        val list = openList()
        edits.beforeReturn = { error("write") }

        // When
        queue.request(makeRequest(campaign), TEST_WINDOW)
        testScheduler.runCurrent()

        // Then
        assertEquals(CampaignNotice.REMINDER_CREATION_FAILED, list.state.value.notice)
        assertEquals(
            listOf(StoreFaultKind.EFFECT_FAILED to "CampaignReminderQueue：IllegalStateException"),
            reporter.faults.map { it.kind to it.detail },
        )
        assertEquals(0, queue.activeCampaignCount)
    }

    /** 驗證等待寫入結束時包含提醒的要求，App 進入背景前才做得完 */
    @Test
    fun waitForCommits_提醒還在建立_等到建立完成() = testQueue {
        // Given
        val gate = holdWrites()
        queue.request(makeRequest(campaign), TEST_WINDOW)
        testScheduler.runCurrent()
        var isFinished = false

        // When
        launch {
            runtime.waitForCommits()
            isFinished = true
        }
        testScheduler.runCurrent()
        assertFalse(isFinished)
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertTrue(isFinished)
        assertEquals("event-new", edits.reminderLinks[campaign.id]?.eventIdentifier)
    }

    /**
     * 建立 [runtime] 與 [queue] 之後執行測試
     *
     * @param body 提出要求並確認結果
     * @return 測試的結果
     */
    private fun testQueue(body: suspend TestScope.() -> Unit): TestResult = runTest {
        runtime = makeTestRuntime(reporter)
        queue = makeReminderQueue(edits, scheduler, runtime)
        body()
    }

    /**
     * 建立一個已經讀到帳本、收取 [queue] 結果的清單
     *
     * @param windowId 清單所屬的視窗
     * @return 新的 Store
     */
    private fun TestScope.openList(windowId: String = TEST_WINDOW): ListStore {
        val store = makeCampaignListStore(
            runtime = makeTestRuntime(),
            windowId = windowId,
            edits = edits,
            orders = orderSource,
            campaigns = campaignSource,
            settingsOpener = MockSystemSettingsOpener(),
            schedule = schedule,
            reminderQueue = queue,
            environmentEvents = AppEnvironmentEventBus(ControlledEnvironmentEvents(), backgroundScope),
            clock = AdjustableClock(taipeiTime("2026-05-12T10:00:00")),
            calendarSource = AdjustableCalendarSource(),
            nameCollator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) },
        )
        testScheduler.runCurrent()
        publishLedger(orderSource, campaignSource, emptyList(), listOf(campaign, other))
        testScheduler.runCurrent()
        return store
    }

    /**
     * 讓之後的寫入停在返回之前
     *
     * @return 完成後寫入才返回
     */
    private fun holdWrites(): CompletableDeferred<Unit> {
        val gate = CompletableDeferred<Unit>()
        edits.beforeReturn = { gate.await() }
        return gate
    }

    /**
     * 要求刪除 [campaign] 並確認
     *
     * @param list 送出意圖的清單
     */
    private fun TestScope.confirmDeletion(list: ListStore) {
        list.send(CampaignListIntent.DeleteRequested(campaign.id))
        list.send(CampaignListIntent.DeleteConfirmed)
        testScheduler.runCurrent()
    }

    /**
     * 要提醒、沒有改名的要求
     *
     * @param target 要提醒的開團
     * @param time 提醒的台北時間
     * @return 提醒要求
     */
    private fun makeRequest(target: Campaign, time: String = "2026-05-19T09:00:00"): CampaignReminderRequest =
        CampaignReminderRequest(
            campaignId = target.id,
            campaignName = target.name,
            previousName = target.name,
            wantsReminder = true,
            reminderEpochMillis = taipeiTime(time).toEpochMilliseconds(),
        )

    /**
     * [campaign] 原本保存的提醒，時間和 [makeRequest] 的不同
     *
     * @return 指向舊事件的提醒
     */
    private fun oldLink(): CampaignReminderLink =
        CampaignReminderLink(campaign.id, "event-old", taipeiTime("2026-05-17T09:00:00"))

    /** 測試使用的視窗 */
    private companion object {

        /** 另一個視窗 */
        const val OTHER_WINDOW = "window-2"
    }
}
