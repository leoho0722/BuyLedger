@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventBus
import com.leoho.buyledger.shared.capabilities.CalendarReminderCreation
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.presentation.FakeLedgerQuerySource
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.statistics.AdjustableCalendarSource
import com.leoho.buyledger.shared.presentation.statistics.AdjustableClock
import com.leoho.buyledger.shared.presentation.statistics.ControlledEnvironmentEvents
import com.leoho.buyledger.shared.presentation.statistics.makeCampaign
import com.leoho.buyledger.shared.presentation.statistics.publishLedger
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest

/** 開團清單的 Store */
private typealias ListStore = Store<CampaignListState, CampaignListIntent, CampaignListOutput>

/** 測試 [CampaignReminderQueue]：兩個清單共用排隊時，同一個開團的提醒與刪除依序處理 */
class CampaignReminderQueueTest {

    /** 要提醒的開團 */
    private val campaign = makeCampaign("A團")

    /** 另一個開團 */
    private val other = makeCampaign("B團")

    /** 兩個清單共用的排隊 */
    private val queue = CampaignReminderQueue()

    /** 由測試送出結果的訂單查詢 */
    private val orderSource = FakeLedgerQuerySource<List<LedgerOrder>>()

    /** 由測試送出結果的開團查詢 */
    private val campaignSource = FakeLedgerQuerySource<List<Campaign>>()

    /** 兩個清單共用的開團與提醒寫入替身 */
    private val edits = FakeCampaignEdits(listOf(campaign, other))

    /** 和寫入共用呼叫紀錄的行事曆 */
    private val scheduler = FakeCalendarReminderScheduler(edits.calls)

    /** 自動停止收單的評估紀錄 */
    private val schedule = CampaignAutoCloseSchedule()

    /** 驗證同一個開團的工作依要求的順序執行，全部完成後排隊不保留這個開團 */
    @Test
    fun inTurn_同一開團的多個工作_依序執行且完成後不保留() = runTest {
        // Given
        val gate = CompletableDeferred<Unit>()
        val finished = mutableListOf<Int>()
        launch {
            queue.inTurn(campaign.id) {
                gate.await()
                finished.add(1)
            }
        }
        launch { queue.inTurn(campaign.id) { finished.add(2) } }
        launch { queue.inTurn(campaign.id) { finished.add(3) } }
        testScheduler.runCurrent()
        assertEquals(emptyList(), finished)
        assertEquals(1, queue.activeCampaignCount)

        // When
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf(1, 2, 3), finished)
        assertEquals(0, queue.activeCampaignCount)
    }

    // spectra-scenario: campaign-calendar-reminder / Two windows save the same campaign with a reminder
    /** 驗證兩個清單先後要求同一個開團的提醒時只建立一個事件，第二個要求看得到第一個存下的提醒 */
    @Test
    fun reminder_兩個清單要求同一開團_只建立一個事件() = runTest {
        // Given
        val first = openList()
        val second = openList()
        val gate = holdWrites()

        // When
        first.send(CampaignListIntent.ReminderRequested(makeRequest(campaign)))
        second.send(CampaignListIntent.ReminderRequested(makeRequest(campaign)))
        testScheduler.runCurrent()
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf("addReminder", "saveReminderLink"), edits.writes.map { it.first() })
        assertEquals("event-new", edits.reminderLinks[campaign.id]?.eventIdentifier)
        assertEquals(0, queue.activeCampaignCount)
    }

    /** 驗證另一個清單改了提醒時間時，依先存下的提醒重建，只留下新的事件 */
    @Test
    fun reminder_另一個清單改了時間_依先存下的提醒重建() = runTest {
        // Given
        val first = openList()
        val second = openList()
        val gate = holdWrites()
        first.send(CampaignListIntent.ReminderRequested(makeRequest(campaign)))
        testScheduler.runCurrent()

        // When
        second.send(CampaignListIntent.ReminderRequested(makeRequest(campaign, "2026-05-18T09:00:00")))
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
    fun reminder_另一個開團還在建立_照常建立() = runTest {
        // Given
        val list = openList()
        val gate = CompletableDeferred<Unit>()
        var isFirstWrite = true
        edits.beforeReturn = {
            if (isFirstWrite) {
                isFirstWrite = false
                gate.await()
            }
        }
        list.send(CampaignListIntent.ReminderRequested(makeRequest(campaign)))
        testScheduler.runCurrent()

        // When
        scheduler.creation = CalendarReminderCreation.Created("event-other")
        list.send(CampaignListIntent.ReminderRequested(makeRequest(other)))
        testScheduler.runCurrent()

        // Then
        assertEquals("event-other", edits.reminderLinks[other.id]?.eventIdentifier)
        assertNull(edits.reminderLinks[campaign.id])
        gate.complete(Unit)
        testScheduler.runCurrent()
        assertEquals("event-new", edits.reminderLinks[campaign.id]?.eventIdentifier)
    }

    // spectra-scenario: campaign-calendar-reminder / The requesting screen closes while a request is waiting
    /** 驗證排隊中的要求所屬的清單關閉後，輪到時照常執行 */
    @Test
    fun close_等待中的要求所屬清單關閉_輪到時照常執行() = runTest {
        // Given
        val first = openList()
        val second = openList()
        val gate = holdWrites()
        first.send(CampaignListIntent.ReminderRequested(makeRequest(campaign)))
        testScheduler.runCurrent()
        second.send(CampaignListIntent.ReminderRequested(makeRequest(campaign, "2026-05-18T09:00:00")))
        testScheduler.runCurrent()

        // When
        second.close()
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
    fun reminder_建立中收到移除要求_建立後移除() = runTest {
        // Given
        val first = openList()
        val second = openList()
        val gate = holdWrites()
        first.send(CampaignListIntent.ReminderRequested(makeRequest(campaign)))
        testScheduler.runCurrent()

        // When
        val removal = makeRequest(campaign).copy(wantsReminder = false)
        second.send(CampaignListIntent.ReminderRequested(removal))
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
    fun delete_提醒正在建立_建立後刪除且不留下事件() = runTest {
        // Given
        val creating = openList()
        val deleting = openList()
        val gate = holdWrites()
        creating.send(CampaignListIntent.ReminderRequested(makeRequest(campaign)))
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
    fun delete_提醒要求排在刪除之後_不建立事件() = runTest {
        // Given
        val deleting = openList()
        val creating = openList()
        val gate = holdWrites()
        confirmDeletion(deleting)

        // When
        creating.send(CampaignListIntent.ReminderRequested(makeRequest(campaign)))
        testScheduler.runCurrent()
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf("removeCampaign"), edits.writes.map { it.first() })
        assertEquals(emptyList(), scheduler.added)
    }

    /** 驗證權限詢問還沒回答時，另一個清單的刪除不必等待，回答後也不為已刪除的開團建立事件 */
    @Test
    fun reminder_權限詢問中_另一個清單的刪除不等待() = runTest {
        // Given
        val creating = openList()
        val deleting = openList()
        val answer = CompletableDeferred<Unit>()
        scheduler.isAccessUndetermined = true
        scheduler.beforeAccess = { answer.await() }
        creating.send(CampaignListIntent.ReminderRequested(makeRequest(campaign)))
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

    /**
     * 建立一個已經讀到帳本、和其他清單共用排隊的清單
     *
     * @return 新的 Store
     */
    private fun TestScope.openList(): ListStore {
        val store = makeCampaignListStore(
            runtime = makeTestRuntime(),
            edits = edits,
            orders = orderSource,
            campaigns = campaignSource,
            scheduler = scheduler,
            settingsOpener = FakeSystemSettingsOpener(),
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
    private fun makeRequest(target: Campaign, time: String = "2026-05-19T09:00:00"): CampaignReminderRequest.Saved =
        CampaignReminderRequest.Saved(
            campaignId = target.id,
            campaignName = target.name,
            previousName = target.name,
            wantsReminder = true,
            reminderEpochMillis = taipeiTime(time).toEpochMilliseconds(),
        )
}
