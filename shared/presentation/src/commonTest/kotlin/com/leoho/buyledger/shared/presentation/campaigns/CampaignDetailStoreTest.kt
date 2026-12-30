@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.CampaignRemoval
import com.leoho.buyledger.shared.data.CampaignSaveOutcome
import com.leoho.buyledger.shared.data.OrderUpdateOutcome
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.SeenOrder
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.FakeLedgerQuerySource
import com.leoho.buyledger.shared.presentation.RecordingFaultReporter
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.StoreTester
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.orderdetail.FakeOrderEdits
import com.leoho.buyledger.shared.presentation.statistics.AdjustableClock
import com.leoho.buyledger.shared.presentation.statistics.makeCampaign
import com.leoho.buyledger.shared.presentation.statistics.makeLedgerOrder
import com.leoho.buyledger.shared.presentation.statistics.publishLedger
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import com.leoho.buyledger.shared.presentation.testStore
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 開團詳情的 `StoreTester` */
private typealias DetailTester = StoreTester<CampaignDetailState, CampaignDetailIntent, CampaignDetailOutput>

/** 測試開團詳情的 Store：內容、篩選、狀態、結團、刪除、關閉要求與收款切換 */
class CampaignDetailStoreTest {

    /** 依 UTF-16 的順序比較 */
    private val collator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) }

    /** 由測試送出結果的訂單查詢 */
    private val orderSource = FakeLedgerQuerySource<List<LedgerOrder>>()

    /** 由測試送出結果的開團查詢 */
    private val campaignSource = FakeLedgerQuerySource<List<Campaign>>()

    /** 由測試送出結果的提醒查詢 */
    private val linkSource = FakeLedgerQuerySource<Map<String, CampaignReminderLink>>()

    /** 開團寫入的替身 */
    private val edits = FakeCampaignEdits()

    /** 訂單寫入的替身 */
    private val orderEdits = FakeOrderEdits()

    /** 和寫入共用呼叫紀錄的行事曆 */
    private val scheduler = FakeCalendarReminderScheduler(edits.calls)

    /** 詳情使用的行事曆提醒，建立詳情時一起建立 */
    private lateinit var reminderQueue: CampaignReminderQueue

    /** 現在時間 */
    private val clock = AdjustableClock(taipeiTime("2026-05-12T10:00:00"))

    /** 顯示中的開團 */
    private val campaign = makeCampaign("A團").copy(notes = "備註")

    /** Amy 已付款的訂單 */
    private val paidOrder = makeLedgerOrder(
        id = "1",
        chargedAmount = "1000",
        date = taipeiTime("2026-05-03T12:00:00"),
        campaignNames = listOf("A團"),
        paymentReceiptStatus = PaymentReceiptStatus.RECEIVED,
    )

    /** Bob 還沒付款的訂單 */
    private val unpaidOrder = makeLedgerOrder(
        id = "2",
        chargedAmount = "500",
        date = taipeiTime("2026-05-04T12:00:00"),
        campaignNames = listOf("A團"),
    ).copy(customer = LedgerCustomer(name = "Bob", initials = "B", tier = CustomerTier.REGULAR))

    /** 全部訂單 */
    private val orders = listOf(paidOrder, unpaidOrder)

    // spectra-scenario: campaign-calendar-reminder / Detail view shows no reminder row when none exists
    /** 驗證讀到開團時顯示結算與依客戶分貨 */
    @Test
    fun results_讀到開團_顯示結算與分貨() = testDetail {
        // Given / When
        val content = loadDetail()

        // Then
        assertEquals("A團", content.name)
        assertEquals("備註", content.notes)
        assertNull(content.reminderEpochMillis)
        val figures = checkNotNull(content.figures)
        assertEquals("1500", figures.settlement.receivables)
        assertEquals("1000", figures.settlement.receivedAmount)
        assertEquals("500", figures.settlement.outstandingAmount)
        assertEquals(2, figures.settlement.expectedArrivalCount)
        assertEquals(0, figures.settlement.arrivedCount)
        assertEquals(listOf("Amy", "Bob"), figures.distribution.map { it.customerName })
        assertEquals(listOf(true, false), figures.distribution.map { it.isFullyReceived })
    }

    /** 驗證只看未收款時只留未收款客戶，結算不受影響並通知父層 */
    @Test
    fun send_只看未收款_只留未收款客戶() = testDetail {
        // Given
        val all = loadDetail()
        val figures = checkNotNull(all.figures)
        val rows = figures.distribution.filterNot { it.isFullyReceived }
        val unpaid = all.copy(figures = figures.copy(distribution = rows))

        // When
        send(CampaignDetailIntent.UnpaidOnlyToggled(true)) { copy(isShowingUnpaidOnly = true) }
        expectOutputs(CampaignDetailOutput.UnpaidOnlyChanged(true))
        send(CampaignDetailIntent.UnpaidOnlyToggled(true))

        // Then
        receive(DetailCalculated(unpaid)) { copy(content = unpaid) }
    }

    /** 驗證清單裡還有其他開團時，顯示與寫入的都是這個開團 */
    @Test
    fun send_其他開團排在前面_顯示與寫入自己的開團() = testDetail {
        // Given
        val other = makeCampaign("B團")

        // When
        val content = loadDetail(listOf(other, campaign))
        send(CampaignDetailIntent.StatusSelected(CampaignStatus.CLOSED)) { copy(isWriting = true) }
        receive(DetailStatusSaved) { copy(isWriting = false) }

        // Then
        assertEquals("A團", content.name)
        assertEquals("1500", content.figures?.settlement?.receivables)
        val saved = campaign.copy(status = CampaignStatus.CLOSED)
        assertEquals(listOf(listOf<Any?>("saveCampaign", saved, campaign)), edits.writes)
    }

    /** 驗證只剩其他開團時要求關閉 */
    @Test
    fun results_清單只剩其他開團_要求關閉() = testDetail {
        // Given
        send(DetailStarted)
        val others = listOf(makeCampaign("B團"))

        // When
        publishLedger(orderSource, campaignSource, orders, others)

        // Then
        val ledger = CampaignLedger(others, orders)
        receive(DetailLedgerReceived(ledger)) {
            copy(inputs = inputs.copy(ledger = ledger, isCloseRequested = true))
        }
        expectOutputs(CampaignDetailOutput.CloseRequested)
    }

    /** 驗證只有其他開團有提醒時不顯示提醒時間 */
    @Test
    fun results_只有其他開團有提醒_不顯示提醒時間() = testDetail {
        // Given
        val content = loadDetail()
        val others = mapOf("other" to CampaignReminderLink("other", "event-other", taipeiTime("2026-05-18T09:00:00")))

        // When
        linkSource.succeed(others)

        // Then
        receive(DetailLinksReceived(others)) { copy(inputs = inputs.copy(reminderLinks = others)) }
        receive(DetailCalculated(content))
        assertNull(content.reminderEpochMillis)
    }

    // spectra-scenario: campaign-calendar-reminder / Detail view shows the reminder when one exists
    /** 驗證讀到提醒時帶入這個開團的提醒時間 */
    @Test
    fun results_讀到提醒_顯示提醒時間() = testDetail {
        // Given
        val content = loadDetail()
        val link = CampaignReminderLink(campaign.id, "event-old", taipeiTime("2026-05-19T09:00:00"))
        val other = CampaignReminderLink("other", "event-other", taipeiTime("2026-05-18T09:00:00"))
        val links = mapOf(other.campaignId to other, campaign.id to link)

        // When
        linkSource.succeed(links)

        // Then
        receive(DetailLinksReceived(links)) { copy(inputs = inputs.copy(reminderLinks = links)) }
        val reminded = content.copy(reminderEpochMillis = link.reminderTimestamp.toEpochMilliseconds())
        receive(DetailCalculated(reminded)) { copy(content = reminded) }
    }

    /** 驗證讀到的開團清單沒有這個開團時只要求關閉一次 */
    @Test
    fun results_開團不存在_要求關閉一次() = testDetail {
        // Given
        send(DetailStarted)

        // When
        publishLedger(orderSource, campaignSource, orders, emptyList())
        val ledger = CampaignLedger(emptyList(), orders)
        receive(DetailLedgerReceived(ledger)) {
            copy(inputs = inputs.copy(ledger = ledger, isCloseRequested = true))
        }
        publishLedger(orderSource, campaignSource, orders, emptyList())
        receive(DetailLedgerReceived(ledger))

        // Then
        expectOutputs(CampaignDetailOutput.CloseRequested)
    }

    /** 驗證開團讀取失敗不算不存在，可以重試 */
    @Test
    fun results_開團讀取失敗_不要求關閉() = testDetail {
        // Given
        send(DetailStarted)

        // When
        campaignSource.fail(changeSequence = 0)
        orderSource.succeed(orders, changeSequence = 0)
        receive(DetailLoadFailed) { copy(content = CampaignDetailContent.Failed) }
        expectFault(StoreFaultKind.LOAD_FAILED)

        // Then
        send(CampaignDetailIntent.RetryRequested) { copy(content = CampaignDetailContent.Loading) }
        testScope.testScheduler.runCurrent()
        assertEquals(1, campaignSource.reloadCount)
    }

    // spectra-scenario: campaign-management / Orders cannot be read
    /** 驗證只有訂單讀取失敗時顯示開團資訊而沒有結算與分貨，重試讀到訂單後恢復 */
    @Test
    fun results_只有訂單讀取失敗_顯示開團且可重試() = testDetail {
        // Given
        val campaigns = listOf(campaign)
        val failed = CampaignLedger(campaigns, null)
        val withoutFigures = calculateCampaignDetail(campaign, failed, null, false, collator)
        assertNull(withoutFigures.figures)
        assertTrue(withoutFigures.isOrderReadFailed)
        send(DetailStarted)
        campaignSource.succeed(campaigns, changeSequence = 0)
        orderSource.fail(changeSequence = 0)
        receive(DetailLedgerReceived(failed)) { copy(inputs = inputs.copy(ledger = failed)) }
        receive(DetailCalculated(withoutFigures)) { copy(content = withoutFigures) }
        expectFault(StoreFaultKind.LOAD_FAILED)

        // When
        send(CampaignDetailIntent.RetryRequested)
        testScope.testScheduler.runCurrent()
        assertEquals(1, orderSource.reloadCount)
        orderSource.succeed(orders, changeSequence = 0)

        // Then
        val ledger = CampaignLedger(campaigns, orders)
        receive(DetailLedgerReceived(ledger)) { copy(inputs = inputs.copy(ledger = ledger)) }
        val content = calculateCampaignDetail(campaign, ledger, null, false, collator)
        receive(DetailCalculated(content)) { copy(content = content) }
    }

    // spectra-scenario: campaign-management / Orders fail after they were read
    /** 驗證讀到過訂單之後開團改名而且訂單讀取失敗時，保留結算與分貨、標示失敗，仍可切換收款與重試 */
    @Test
    fun results_讀到過之後訂單讀取失敗_保留結算並可重試() = testDetail {
        // Given
        val campaigns = listOf(campaign)
        val content = loadDetail(campaigns)
        val renamed = listOf(campaign.copy(name = "B團"))
        val changeSequence = maxOf(orderSource.nextSequence, campaignSource.nextSequence)

        // When
        orderSource.fail(changeSequence = changeSequence)
        campaignSource.succeed(renamed, changeSequence)

        // Then
        val failed = CampaignLedger(campaigns, orders).withFailedOrders(renamed)
        receive(DetailLedgerReceived(failed)) { copy(inputs = inputs.copy(ledger = failed)) }
        val kept = content.copy(name = "B團", isOrderReadFailed = true)
        receive(DetailCalculated(kept)) { copy(content = kept) }
        expectFault(StoreFaultKind.LOAD_FAILED)
        orderEdits.storeOrders(*orders.toTypedArray())
        send(CampaignDetailIntent.ReceiptToggleTapped(unpaidOrder.id)) { writingReceipts(unpaidOrder.id) }
        receive(DetailReceiptFinished(unpaidOrder.id, notice = null)) { writingReceipts() }
        send(CampaignDetailIntent.RetryRequested)
        testScope.testScheduler.runCurrent()
        assertEquals(1, orderSource.reloadCount)
    }

    // spectra-scenario: campaign-management / Campaigns fail after they were read
    /** 驗證讀到過之後開團讀取失敗時，不採用新的訂單，保留結算並標示失敗，重試讀到後顯示新的訂單 */
    @Test
    fun results_讀到過之後開團讀取失敗_保留結算並可重試() = testDetail {
        // Given
        val campaigns = listOf(campaign)
        val content = loadDetail(campaigns)
        val received = orders.map { it.copy(paymentReceiptStatus = PaymentReceiptStatus.RECEIVED) }
        val changeSequence = maxOf(orderSource.nextSequence, campaignSource.nextSequence)

        // When
        orderSource.succeed(received, changeSequence)
        campaignSource.fail(changeSequence = changeSequence)

        // Then
        val failed = CampaignLedger(campaigns, orders).withFailedOrders(campaigns)
        receive(DetailLedgerReceived(failed)) { copy(inputs = inputs.copy(ledger = failed)) }
        val kept = content.copy(isOrderReadFailed = true)
        receive(DetailCalculated(kept)) { copy(content = kept) }
        expectFault(StoreFaultKind.LOAD_FAILED)

        send(CampaignDetailIntent.RetryRequested)
        testScope.testScheduler.runCurrent()
        assertEquals(1, campaignSource.reloadCount)
        campaignSource.succeed(campaigns, changeSequence)
        val ledger = CampaignLedger(campaigns, received)
        receive(DetailLedgerReceived(ledger)) { copy(inputs = inputs.copy(ledger = ledger)) }
        val updated = calculateCampaignDetail(campaign, ledger, null, false, collator)
        receive(DetailCalculated(updated)) { copy(content = updated) }
    }

    /** 驗證變更狀態以寫入當下讀到的開團為基底，寫入中忽略其他寫入 */
    @Test
    fun send_變更狀態_以目前開團為基底寫入() = testDetail {
        // Given
        loadDetail()
        val current = campaign.copy(notes = "別處改過")
        edits.campaigns = listOf(current)

        // When
        send(CampaignDetailIntent.StatusSelected(CampaignStatus.CLOSED)) { copy(isWriting = true) }
        send(CampaignDetailIntent.StatusSelected(CampaignStatus.CLOSED))
        send(CampaignDetailIntent.SettleTapped)
        send(CampaignDetailIntent.DeleteTapped)

        // Then
        receive(DetailStatusSaved) { copy(isWriting = false) }
        assertEquals(
            listOf(listOf<Any?>("saveCampaign", current.copy(status = CampaignStatus.CLOSED), current)),
            edits.writes,
        )
    }

    /** 驗證選擇原本的狀態時不寫入 */
    @Test
    fun send_狀態相同_不寫入() = testDetail {
        // Given
        loadDetail()

        // When
        send(CampaignDetailIntent.StatusSelected(CampaignStatus.ONGOING))
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(emptyList(), edits.calls)
    }

    /** 驗證寫入當下開團已經在別處刪除時顯示通知，不重新建立 */
    @Test
    fun send_開團已在別處刪除_顯示通知且不寫入() = testDetail {
        // Given
        loadDetail()
        edits.campaigns = emptyList()

        // When
        send(CampaignDetailIntent.StatusSelected(CampaignStatus.CLOSED)) { copy(isWriting = true) }

        // Then
        receive(DetailStatusFailed) { copy(isWriting = false, notice = CampaignNotice.STATUS_CHANGE_FAILED) }
        assertEquals(emptyList(), edits.writes)
    }

    // spectra-scenario: campaign-write-ordering / Failed status change leaves the status unchanged
    /** 驗證寫入失敗與衝突時顯示通知，內容不變 */
    @Test
    fun send_狀態寫入失敗或衝突_顯示通知() = testDetail {
        // Given
        loadDetail()
        edits.saveResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)

        // When / Then
        send(CampaignDetailIntent.StatusSelected(CampaignStatus.CLOSED)) { copy(isWriting = true) }
        receive(DetailStatusFailed) { copy(isWriting = false, notice = CampaignNotice.STATUS_CHANGE_FAILED) }
        send(CampaignDetailIntent.NoticeDismissed) { copy(notice = null) }

        for (outcome in listOf(CampaignSaveOutcome.Conflict(campaign), CampaignSaveOutcome.NameTaken)) {
            edits.saveResult = PersistenceResult.Success(outcome)
            send(CampaignDetailIntent.StatusSelected(CampaignStatus.CLOSED)) { copy(isWriting = true) }
            receive(DetailStatusFailed) { copy(isWriting = false, notice = CampaignNotice.STATUS_CHANGE_FAILED) }
            send(CampaignDetailIntent.NoticeDismissed) { copy(notice = null) }
        }
    }

    // spectra-scenario: campaign-management / Settle a closed campaign
    /** 驗證確認結團後記錄結團日期且不改狀態 */
    @Test
    fun send_確認結團_記錄結團日期() = testDetail {
        // Given
        val closed = campaign.copy(status = CampaignStatus.CLOSED)
        loadDetail(listOf(closed))
        send(CampaignDetailIntent.SettleTapped) {
            copy(confirmation = CampaignDetailConfirmation(CampaignConfirmationKind.SETTLEMENT, "A團"))
        }

        // When
        send(CampaignDetailIntent.ConfirmationAccepted) { copy(confirmation = null, isWriting = true) }

        // Then
        receive(DetailSettlementSaved) { copy(isWriting = false) }
        assertEquals(
            listOf(listOf<Any?>("saveCampaign", closed.copy(settledDate = clock.instant), closed)),
            edits.writes,
        )
    }

    /** 驗證確認框開啟時開團已在別處結團，確認後不改寫結團日期 */
    @Test
    fun send_確認結團時已在別處結團_不寫入() = testDetail {
        // Given
        loadDetail()
        send(CampaignDetailIntent.SettleTapped) {
            copy(confirmation = CampaignDetailConfirmation(CampaignConfirmationKind.SETTLEMENT, "A團"))
        }
        edits.campaigns = listOf(campaign.copy(settledDate = taipeiTime("2026-05-10T12:00:00")))

        // When
        send(CampaignDetailIntent.ConfirmationAccepted) { copy(confirmation = null, isWriting = true) }

        // Then
        receive(DetailSettlementSaved) { copy(isWriting = false) }
        assertEquals(emptyList(), edits.writes)
    }

    // spectra-scenario: campaign-write-ordering / Failed settle leaves the campaign unsettled
    /** 驗證結團沒有寫入成功時顯示通知 */
    @Test
    fun send_結團寫入失敗_顯示通知() = testDetail {
        // Given
        loadDetail()
        edits.saveResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        send(CampaignDetailIntent.SettleTapped) {
            copy(confirmation = CampaignDetailConfirmation(CampaignConfirmationKind.SETTLEMENT, "A團"))
        }

        // When
        send(CampaignDetailIntent.ConfirmationAccepted) { copy(confirmation = null, isWriting = true) }

        // Then
        receive(DetailSettlementFailed) { copy(isWriting = false, notice = CampaignNotice.SETTLEMENT_FAILED) }
    }

    /** 驗證已結團的開團不再詢問結團 */
    @Test
    fun send_已結團_不詢問結團() = testDetail {
        // Given
        loadDetail(listOf(campaign.copy(settledDate = clock.instant)))

        // When / Then
        send(CampaignDetailIntent.SettleTapped)
    }

    /** 驗證取消確認不寫入 */
    @Test
    fun send_取消確認_不寫入() = testDetail {
        // Given
        loadDetail()
        send(CampaignDetailIntent.DeleteTapped) {
            copy(confirmation = CampaignDetailConfirmation(CampaignConfirmationKind.DELETION, "A團"))
        }

        // When
        send(CampaignDetailIntent.ConfirmationCancelled) { copy(confirmation = null) }
        send(CampaignDetailIntent.ConfirmationAccepted)

        // Then
        assertEquals(emptyList(), edits.calls)
    }

    /** 驗證刪除中開團從清單消失不要求關閉，刪除完成後才以資料庫移除的名稱通知並關閉 */
    @Test
    fun send_確認刪除_完成後通知並要求關閉() = testDetail {
        // Given
        edits.removeResult = PersistenceResult.Success(CampaignRemoval("A團改名", "event-old"))
        val gate = CompletableDeferred<Unit>()
        loadDetail()
        edits.beforeReturn = { gate.await() }
        confirmDeletion()

        // When
        publishLedger(orderSource, campaignSource, orders, emptyList())
        val ledger = CampaignLedger(emptyList(), orders)
        receive(DetailLedgerReceived(ledger)) { copy(inputs = inputs.copy(ledger = ledger)) }
        gate.complete(Unit)

        // Then
        receive(DetailDeleted("A團改名", isEventRemoved = true)) {
            copy(inputs = inputs.copy(isCloseRequested = true))
        }
        expectOutputs(CampaignDetailOutput.CampaignDeleted("A團改名"), CampaignDetailOutput.CloseRequested)
        assertEquals(listOf("removeCampaign", "removeReminder"), edits.writes.map { it.first() })
    }

    /** 驗證開團在別處已經先刪除時只要求關閉，不通知父層 */
    @Test
    fun send_確認刪除而別處已刪除_只要求關閉() = testDetail {
        // Given
        edits.removeResult = PersistenceResult.Success(null)
        loadDetail()

        // When
        confirmDeletion()

        // Then
        receive(DetailDeleted(name = null, isEventRemoved = true)) {
            copy(inputs = inputs.copy(isCloseRequested = true))
        }
        expectOutputs(CampaignDetailOutput.CloseRequested)
    }

    /** 驗證刪除後事件沒有移除成功時，交給清單告知一次 */
    @Test
    fun send_刪除後事件移除失敗_交給清單告知一次() = testDetail {
        // Given
        edits.removeResult = PersistenceResult.Success(CampaignRemoval("A團", "event-old"))
        scheduler.isRemovalSuccessful = false
        val notices = testScope.collectNotices(reminderQueue)
        loadDetail()

        // When
        confirmDeletion()

        // Then
        receive(DetailDeleted("A團", isEventRemoved = false)) {
            copy(inputs = inputs.copy(isCloseRequested = true))
        }
        expectOutputs(CampaignDetailOutput.CampaignDeleted("A團"), CampaignDetailOutput.CloseRequested)
        receive(DetailReminderRemovalFailureReported)
        assertEquals(listOf(CampaignNotice.REMINDER_REMOVAL_AFTER_DELETE_FAILED), notices)
    }

    /** 驗證事件移除失敗後畫面立刻關閉詳情，清單仍告知一次，不另外計入關閉後的失敗 */
    @Test
    fun close_刪除完成後立刻關閉_清單仍告知一次() = runTest {
        // Given
        edits.removeResult = PersistenceResult.Success(CampaignRemoval("A團", "event-old"))
        scheduler.isRemovalSuccessful = false
        val runtime = makeTestRuntime()
        val store = openStore(runtime)
        val notices = collectNotices(reminderQueue)
        val closing = backgroundScope.launch {
            store.outputSequence.first { it > 0 }
            store.close()
        }
        store.send(CampaignDetailIntent.DeleteTapped)

        // When
        store.send(CampaignDetailIntent.ConfirmationAccepted)
        testScheduler.runCurrent()

        // Then
        assertTrue(closing.isCompleted)
        assertEquals(listOf(CampaignNotice.REMINDER_REMOVAL_AFTER_DELETE_FAILED), notices)
        assertEquals(0L, runtime.lateFailureCount.value)
    }

    /** 驗證刪除沒有寫入成功時顯示通知，留在詳情 */
    @Test
    fun send_刪除寫入失敗_顯示通知() = testDetail {
        // Given
        edits.removeResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        loadDetail()

        // When
        confirmDeletion()

        // Then
        receive(DetailDeletionFailed) {
            copy(
                isWriting = false,
                notice = CampaignNotice.DELETE_FAILED,
                inputs = inputs.copy(isDeleting = false),
            )
        }
    }

    // spectra-scenario: app-layer-boundaries / Cross-feature intent is written by the screen's own store
    /** 驗證點選收款狀態時以畫面看到的訂單寫入相反的狀態，不同訂單可以同時寫入，同一筆寫入中不重複寫入 */
    @Test
    fun send_切換收款_寫入相反狀態() = testDetail {
        // Given
        loadDetail()
        orderEdits.storeOrders(paidOrder, unpaidOrder)

        // When
        send(CampaignDetailIntent.ReceiptToggleTapped(paidOrder.id)) { writingReceipts(paidOrder.id) }
        send(CampaignDetailIntent.ReceiptToggleTapped(paidOrder.id))
        send(CampaignDetailIntent.ReceiptToggleTapped(unpaidOrder.id)) {
            writingReceipts(paidOrder.id, unpaidOrder.id)
        }
        send(CampaignDetailIntent.ReceiptToggleTapped("missing"))

        // Then
        receive(DetailReceiptFinished(paidOrder.id, notice = null)) { writingReceipts(unpaidOrder.id) }
        receive(DetailReceiptFinished(unpaidOrder.id, notice = null)) { writingReceipts() }
        assertEquals(
            listOf(
                listOf("updateReceiptStatus", SeenOrder(paidOrder.id, paidOrder.status), PaymentReceiptStatus.PENDING),
                listOf(
                    "updateReceiptStatus",
                    SeenOrder(unpaidOrder.id, unpaidOrder.status),
                    PaymentReceiptStatus.RECEIVED,
                ),
            ),
            orderEdits.calls,
        )
    }

    // spectra-scenario: order-write-ordering / Failed receipt status change leaves the order untouched
    /** 驗證收款狀態寫入失敗時顯示通知，內容不變且可以再試一次 */
    @Test
    fun send_收款寫入失敗_顯示通知且內容不變() = testDetail {
        // Given
        loadDetail()
        orderEdits.updateResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)

        // When
        send(CampaignDetailIntent.ReceiptToggleTapped(unpaidOrder.id)) { writingReceipts(unpaidOrder.id) }

        // Then
        receive(DetailReceiptFinished(unpaidOrder.id, CampaignNotice.RECEIPT_CHANGE_FAILED)) {
            writingReceipts().copy(notice = CampaignNotice.RECEIPT_CHANGE_FAILED)
        }
    }

    /** 驗證訂單已在別處合併或刪除時不寫入，並告知這次沒有變更 */
    @Test
    fun send_訂單已在別處合併或刪除_告知沒有變更() = testDetail {
        // Given
        loadDetail()
        val notice = CampaignNotice.RECEIPT_ORDER_CHANGED_ELSEWHERE
        val merged = unpaidOrder.copy(status = OrderStatus.MERGED)
        orderEdits.updateResult = PersistenceResult.Success(OrderUpdateOutcome.Conflict(listOf(merged)))

        // When / Then
        send(CampaignDetailIntent.ReceiptToggleTapped(unpaidOrder.id)) { writingReceipts(unpaidOrder.id) }
        receive(DetailReceiptFinished(unpaidOrder.id, notice)) { writingReceipts().copy(notice = notice) }
        send(CampaignDetailIntent.NoticeDismissed) { copy(notice = null) }

        orderEdits.updateResult = null
        send(CampaignDetailIntent.ReceiptToggleTapped(unpaidOrder.id)) { writingReceipts(unpaidOrder.id) }
        receive(DetailReceiptFinished(unpaidOrder.id, notice)) { writingReceipts().copy(notice = notice) }
    }

    /** 驗證點選編輯送出表單目的地 */
    @Test
    fun send_編輯_送出表單目的地() = testDetail {
        // Given
        loadDetail()

        // When
        send(CampaignDetailIntent.EditTapped)

        // Then
        expectOutputs(CampaignDetailOutput.Navigate(Destination.CampaignForm(campaign.id)))
    }

    /** 驗證送出後同一輪關閉，仍寫入一次 */
    @Test
    fun close_送出後同一輪關閉_仍寫入一次() = runTest {
        // Given
        val store = openStore(makeTestRuntime())

        // When
        store.send(CampaignDetailIntent.StatusSelected(CampaignStatus.CLOSED))
        store.send(CampaignDetailIntent.StatusSelected(CampaignStatus.CLOSED))
        store.send(CampaignDetailIntent.ReceiptToggleTapped(unpaidOrder.id))
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1, edits.writes.size)
        assertEquals(1, orderEdits.calls.size)
    }

    /** 驗證關閉後才知道寫入失敗時告知使用者一次 */
    @Test
    fun close_寫入在關閉後失敗_告知使用者一次() = runTest {
        // Given
        edits.saveResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        val runtime = makeTestRuntime()
        val store = openStore(runtime)

        // When
        store.send(CampaignDetailIntent.StatusSelected(CampaignStatus.CLOSED))
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1L, runtime.lateFailureCount.value)
    }

    // spectra-scenario: shared-presentation-store / Leaving the campaign detail while its deletion is running
    // spectra-scenario: campaign-write-ordering / Calendar failure does not resurrect the campaign
    /** 驗證刪除在詳情關閉後只有事件沒有移除時，計入要告知使用者的失敗，不再由清單告知 */
    @Test
    fun close_事件移除在關閉後失敗_計入要告知的失敗() = runTest {
        // Given
        edits.removeResult = PersistenceResult.Success(CampaignRemoval("A團", "event-old"))
        scheduler.isRemovalSuccessful = false
        val reporter = RecordingFaultReporter()
        val runtime = makeTestRuntime(reporter)
        val store = openStore(runtime)
        val notices = collectNotices(reminderQueue)
        store.send(CampaignDetailIntent.DeleteTapped)

        // When
        store.send(CampaignDetailIntent.ConfirmationAccepted)
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf("removeCampaign", "removeReminder"), edits.writes.map { it.first() })
        assertEquals(1L, runtime.lateFailureCount.value)
        assertEquals(
            listOf(StoreFaultKind.LATE_COMMIT_FAILED to "CampaignDetailReducer：DELETE，ReminderRemovalFailed"),
            reporter.faults.map { it.kind to it.detail },
        )
        assertEquals(emptyList(), notices)
    }

    /**
     * 開始讀取並說明到內容算好為止
     *
     * @param campaigns 讀到的開團，第一個是詳情顯示的開團
     * @return 算好的內容
     */
    private fun DetailTester.loadDetail(campaigns: List<Campaign> = listOf(campaign)): CampaignDetailContent.Loaded {
        edits.campaigns = campaigns
        val ledger = CampaignLedger(campaigns, orders)
        val content = calculateCampaignDetail(campaigns.first { it.id == campaign.id }, ledger, null, false, collator)
        send(DetailStarted)
        publishLedger(orderSource, campaignSource, orders, campaigns)
        receive(DetailLedgerReceived(ledger)) { copy(inputs = inputs.copy(ledger = ledger)) }
        receive(DetailCalculated(content)) { copy(content = content) }
        return content
    }

    /**
     * 正在寫入收款狀態的訂單改成 [orderIds]
     *
     * @param orderIds 訂單編號
     * @return 新的狀態
     */
    private fun CampaignDetailState.writingReceipts(vararg orderIds: String): CampaignDetailState =
        copy(inputs = inputs.copy(receiptWritingOrderIds = orderIds.toSet()))

    /** 點選刪除並確認 */
    private fun DetailTester.confirmDeletion() {
        send(CampaignDetailIntent.DeleteTapped) {
            copy(confirmation = CampaignDetailConfirmation(CampaignConfirmationKind.DELETION, "A團"))
        }
        send(CampaignDetailIntent.ConfirmationAccepted) {
            copy(confirmation = null, isWriting = true, inputs = inputs.copy(isDeleting = true))
        }
    }

    /**
     * 建立已經讀到 [campaign] 的 Store，並建立它使用的 [reminderQueue]
     *
     * @param runtime 執行環境
     * @return 新的 Store
     */
    private fun TestScope.openStore(
        runtime: StoreRuntime,
    ): Store<CampaignDetailState, CampaignDetailIntent, CampaignDetailOutput> {
        edits.campaigns = listOf(campaign)
        reminderQueue = makeReminderQueue(edits, scheduler, runtime)
        val store = makeCampaignDetailStore(
            runtime = runtime,
            windowId = TEST_WINDOW,
            campaignId = campaign.id,
            isShowingUnpaidOnly = false,
            edits = edits,
            orderEdits = orderEdits,
            orders = orderSource,
            campaigns = campaignSource,
            reminderLinks = linkSource,
            reminderQueue = reminderQueue,
            clock = clock,
            nameCollator = collator,
        )
        testScheduler.runCurrent()
        publishLedger(orderSource, campaignSource, orders, listOf(campaign))
        testScheduler.runCurrent()
        return store
    }

    /**
     * 以 `StoreTester` 執行詳情測試，結束時兩個訂閱還在
     *
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testDetail(body: suspend DetailTester.() -> Unit): TestResult = testStore(
        makeReducer = {
            reminderQueue = makeReminderQueue(edits, scheduler)
            CampaignDetailReducer(
                windowId = TEST_WINDOW,
                campaignId = campaign.id,
                isShowingUnpaidOnly = false,
                edits = edits,
                orderEdits = orderEdits,
                orders = orderSource,
                campaigns = campaignSource,
                reminderLinks = linkSource,
                reminderQueue = reminderQueue,
                clock = clock,
                nameCollator = collator,
            )
        },
        runningEffects = setOf<EffectKey>(
            CampaignDetailEffectKey.OBSERVE_LEDGER,
            CampaignDetailEffectKey.OBSERVE_REMINDER_LINKS,
        ),
        body = body,
    )
}
