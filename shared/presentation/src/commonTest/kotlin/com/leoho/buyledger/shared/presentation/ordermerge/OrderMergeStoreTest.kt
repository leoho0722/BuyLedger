@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.ordermerge

import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.OrderSnapshot
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.presentation.FakeLedgerQuerySource
import com.leoho.buyledger.shared.presentation.RecordingFaultReporter
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.orderdetail.FakeOrderEdits
import com.leoho.buyledger.shared.presentation.orderdetail.testOrder
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.statistics.AdjustableCalendarSource
import com.leoho.buyledger.shared.presentation.statistics.AdjustableClock
import com.leoho.buyledger.shared.presentation.statistics.LedgerMoment
import com.leoho.buyledger.shared.presentation.statistics.taipeiCalendar
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import com.leoho.buyledger.shared.presentation.testStore
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertNull
import kotlin.test.assertSame
import kotlin.test.assertTrue

/** 合併訂單的 Store */
private typealias MergeStore = Store<OrderMergeState, OrderMergeIntent, OrderMergeOutput>

/** 測試合併訂單的 Store：候選清單、選取、照片挑選、取消與失敗 */
class OrderMergeStoreTest {

    /** 由測試送出結果的訂單查詢 */
    private val source = FakeLedgerQuerySource<List<LedgerOrder>>()

    /** 提供來源訂單與照片的訂單操作 */
    private val edits = FakeOrderEdits()

    /** 建立候選區段的時間 */
    private val clock = AdjustableClock(taipeiTime("2026-05-12T12:00:00"))

    /** 候選區段的曆法 */
    private val calendar = AdjustableCalendarSource()

    /** 收下錯誤回報 */
    private val reporter = RecordingFaultReporter()

    /** 主訂單 */
    private val primary = testOrder(id = "O1", date = taipeiTime("2026-05-10T09:00:00"), chargedAmount = "1000")

    /** 第一筆候選訂單 */
    private val secondary = testOrder(id = "O2", date = taipeiTime("2026-05-11T09:00:00"), chargedAmount = "2000")

    /** 第二筆候選訂單 */
    private val other = testOrder(id = "O3", date = taipeiTime("2026-05-09T09:00:00"))

    /** 驗證讀到訂單後列出候選，不含主訂單 */
    @Test
    fun results_讀到訂單_列出候選() = runTest {
        // Given / When
        val store = openStore(primary, secondary, other)

        // Then
        assertEquals(listOf("O2", "O3"), candidateIds(store))
        assertEquals(OrderMergeStep.SelectCandidate, store.state.value.step)
    }

    /** 驗證搜尋只篩選既有的列，不重新建立列 */
    @Test
    fun send_輸入搜尋文字_篩選既有的列() = runTest {
        // Given
        val store = openStore(primary, secondary, other)
        val row = sections(store).flatMap { it.candidates }.first { it.id == "O2" }

        // When
        store.send(OrderMergeIntent.SearchTextChanged("O2"))

        // Then
        assertEquals("O2", store.state.value.searchText)
        assertEquals(listOf("O2"), candidateIds(store))
        assertSame(row, sections(store).single().candidates.single())
    }

    // spectra-scenario: order-merge / Combined photos within the limit
    /** 驗證照片合計不超過上限時直接完成，照片依主訂單在前的順序全部保留 */
    @Test
    fun send_照片未超過上限_直接完成() = runTest {
        // Given
        val store = openStore(primary, secondary)
        givePhotos(primary, "p1", "p2")
        givePhotos(secondary, "s1", "s2", "s3")

        // When
        store.send(OrderMergeIntent.CandidateTapped("O2"))
        testScheduler.runCurrent()

        // Then
        val completion = assertIs<OrderMergeOutput.SourcesSelected>(store.takeOutputs().single())
        assertEquals(OrderEditSeed.Merge("O1", "O2", listOf("p1", "p2", "s1", "s2", "s3")), completion.seed)
        val fetched = listOf("O1", "O2").map { listOf<Any>("fetchCurrentOrder", it) }
        assertEquals(fetched, edits.calls)
        assertTrue(store.state.value.isFinished)
        assertNull(store.state.value.loadingCandidateId)
    }

    // spectra-scenario: order-merge / Combined photos exceed the limit
    /** 驗證照片超過上限時進入挑選步驟，主訂單的照片在前；預選前五張、勾滿後不能再加，確認後依順序保留 */
    @Test
    fun send_照片超過上限_挑選後依順序保留() = runTest {
        // Given
        val store = openStore(primary, secondary)
        givePhotos(primary, "p1", "p2", "p3", "p4")
        givePhotos(secondary, "s1", "s2", "s3")
        store.send(OrderMergeIntent.CandidateTapped("O2"))
        testScheduler.runCurrent()
        assertEquals(listOf(0, 1, 2, 3, 4), selected(store))
        assertEquals(listOf("p1", "p2", "p3", "p4", "s1", "s2", "s3"), photoStep(store).photos.map { it.sha256 })
        assertEquals(5, photoStep(store).maximumCount)

        // When
        store.send(OrderMergeIntent.PhotoToggled(6))
        assertEquals(listOf(0, 1, 2, 3, 4), selected(store))
        store.send(OrderMergeIntent.PhotoToggled(0))
        store.send(OrderMergeIntent.PhotoToggled(6))
        store.send(OrderMergeIntent.PhotoSelectionConfirmed)
        testScheduler.runCurrent()

        // Then
        val completion = completion(store)
        assertEquals(listOf("p2", "p3", "p4", "s1", "s3"), completion.seed.keptPhotoHashes)
    }

    /** 驗證挑選照片可以取消勾選再加回，超出範圍的位置沒有作用 */
    @Test
    fun send_切換照片_更新勾選() = runTest {
        // Given
        val store = openPhotoStep()

        // When
        store.send(OrderMergeIntent.PhotoToggled(2))
        store.send(OrderMergeIntent.PhotoToggled(9))
        store.send(OrderMergeIntent.PhotoToggled(-1))

        // Then
        assertEquals(listOf(0, 1, 3, 4), selected(store))
        assertEquals(4, photoStep(store).selectedCount)
        store.send(OrderMergeIntent.PhotoToggled(5))
        assertEquals(listOf(0, 1, 3, 4, 5), selected(store))
    }

    /** 驗證返回候選清單後丟棄挑選中的照片，再點選同一筆時回到預設的前五張 */
    @Test
    fun send_返回候選清單_清掉挑選() = runTest {
        // Given
        val store = openPhotoStep()
        store.send(OrderMergeIntent.PhotoToggled(0))
        assertEquals(listOf(1, 2, 3, 4), selected(store))

        // When
        store.send(OrderMergeIntent.BackToCandidatesTapped)
        store.send(OrderMergeIntent.PhotoSelectionConfirmed)
        testScheduler.runCurrent()

        // Then
        assertEquals(OrderMergeStep.SelectCandidate, store.state.value.step)
        assertNull(store.state.value.pendingSecondaryId)
        assertEquals(emptyList(), store.takeOutputs())
        store.send(OrderMergeIntent.CandidateTapped("O2"))
        testScheduler.runCurrent()
        assertEquals(listOf(0, 1, 2, 3, 4), selected(store))
    }

    /** 驗證讀取來源訂單失敗時停在候選清單並說明，看完後可以重新點選 */
    @Test
    fun send_來源訂單讀取失敗_說明後可以重試() = runTest {
        // Given
        val store = openStore(primary, secondary)
        edits.fetchFailure = PersistenceFailure.DatabaseUnavailable
        store.send(OrderMergeIntent.CandidateTapped("O2"))
        testScheduler.runCurrent()
        assertEquals(OrderMergeNotice.LOAD_FAILED, store.state.value.notice)
        assertNull(store.state.value.loadingCandidateId)
        assertEquals(emptyList(), store.takeOutputs())
        assertEquals(listOf(StoreFaultKind.LOAD_FAILED), reporter.faults.map { it.kind })

        // When
        store.send(OrderMergeIntent.NoticeDismissed)
        assertNull(store.state.value.notice)
        edits.fetchFailure = null
        store.send(OrderMergeIntent.CandidateTapped("O2"))
        testScheduler.runCurrent()

        // Then
        assertIs<OrderMergeOutput.SourcesSelected>(store.takeOutputs().single())
    }

    /** 驗證點選的訂單已經刪除時說明來源已變更 */
    @Test
    fun send_候選已經刪除_說明來源已變更() = runTest {
        // Given
        val store = openStore(primary, secondary)
        edits.stored.remove("O2")

        // When
        store.send(OrderMergeIntent.CandidateTapped("O2"))
        testScheduler.runCurrent()

        // Then
        assertEquals(OrderMergeNotice.SOURCES_CHANGED, store.state.value.notice)
        assertEquals(emptyList(), store.takeOutputs())
    }

    /** 驗證點選的訂單已經在別處合併時說明來源已變更 */
    @Test
    fun send_候選已經合併_說明來源已變更() = runTest {
        // Given
        val store = openStore(primary, secondary)
        edits.storeOrders(secondary.copy(status = OrderStatus.MERGED))

        // When
        store.send(OrderMergeIntent.CandidateTapped("O2"))
        testScheduler.runCurrent()

        // Then
        assertEquals(OrderMergeNotice.SOURCES_CHANGED, store.state.value.notice)
    }

    /** 驗證取消後只要求關閉一次，之後的操作沒有作用 */
    @Test
    fun send_取消_只要求關閉一次() = runTest {
        // Given
        val store = openStore(primary, secondary)

        // When
        store.send(OrderMergeIntent.CancelTapped)
        store.send(OrderMergeIntent.CancelTapped)
        store.send(OrderMergeIntent.CandidateTapped("O2"))
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf<OrderMergeOutput>(OrderMergeOutput.CloseRequested), store.takeOutputs())
        assertEquals(emptyList(), edits.calls)
    }

    /** 驗證讀取途中取消後不送出合併結果 */
    @Test
    fun send_讀取途中取消_不送出結果() = runTest {
        // Given
        val store = openStore(primary, secondary)
        val gate = CompletableDeferred<Unit>()
        edits.beforeReturn = { gate.await() }
        store.send(OrderMergeIntent.CandidateTapped("O2"))
        testScheduler.runCurrent()

        // When
        store.send(OrderMergeIntent.CancelTapped)
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf<OrderMergeOutput>(OrderMergeOutput.CloseRequested), store.takeOutputs())
    }

    /** 驗證讀取途中改點另一筆時只送出後一筆的結果 */
    @Test
    fun send_讀取途中改選_只送出後一筆() = runTest {
        // Given
        val store = openStore(primary, secondary, other)
        val gate = CompletableDeferred<Unit>()
        edits.beforeReturn = { gate.await() }
        store.send(OrderMergeIntent.CandidateTapped("O2"))
        testScheduler.runCurrent()

        // When
        store.send(OrderMergeIntent.CandidateTapped("O3"))
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals("O3", completion(store).seed.secondaryId)
    }

    /** 驗證不在候選清單裡的編號沒有作用 */
    @Test
    fun send_不是候選的編號_沒有作用() = runTest {
        // Given
        val store = openStore(primary, secondary)

        // When
        store.send(OrderMergeIntent.CandidateTapped("O1"))
        store.send(OrderMergeIntent.CandidateTapped("missing"))
        testScheduler.runCurrent()

        // Then
        assertEquals(emptyList(), edits.calls)
    }

    /** 驗證讀到的訂單沒有主訂單時要求關閉一次 */
    @Test
    fun results_主訂單不在_要求關閉() = runTest {
        // Given
        val store = openStore(primary, secondary)

        // When
        source.succeed(listOf(secondary))
        testScheduler.runCurrent()
        source.succeed(emptyList())
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf<OrderMergeOutput>(OrderMergeOutput.CloseRequested), store.takeOutputs())
    }

    /** 驗證主訂單在別處合併後要求關閉 */
    @Test
    fun results_主訂單已經合併_要求關閉() = runTest {
        // Given
        val store = openStore(primary, secondary)

        // When
        source.succeed(listOf(primary.copy(status = OrderStatus.MERGED), secondary))
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf<OrderMergeOutput>(OrderMergeOutput.CloseRequested), store.takeOutputs())
    }

    /** 驗證讀取失敗不要求關閉，已經顯示的候選保留 */
    @Test
    fun results_顯示中讀取失敗_保留候選() = runTest {
        // Given
        val store = openStore(primary, secondary)

        // When
        source.fail()
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf("O2"), candidateIds(store))
        assertEquals(emptyList(), store.takeOutputs())
    }

    /** 驗證第一次讀取失敗後可以重試 */
    @Test
    fun send_第一次讀取失敗後重試_重新列出() = runTest {
        // Given
        val store = makeStore()
        source.fail()
        testScheduler.runCurrent()
        assertEquals(OrderMergeContent.Failed, store.state.value.content)

        // When
        store.send(OrderMergeIntent.RetryRequested)
        assertEquals(OrderMergeContent.Loading, store.state.value.content)
        testScheduler.runCurrent()
        source.succeed(listOf(primary, secondary))
        testScheduler.runCurrent()

        // Then
        assertEquals(1, source.reloadCount)
        assertEquals(listOf("O2"), candidateIds(store))
    }

    /** 驗證按下重試之前已經列出候選時保留清單，重讀失敗也不蓋掉它 */
    @Test
    fun send_已有候選時重試又失敗_保留候選() = runTest {
        // Given
        val store = openStore(primary, secondary)

        // When
        store.send(OrderMergeIntent.RetryRequested)
        testScheduler.runCurrent()
        source.fail()
        testScheduler.runCurrent()

        // Then
        assertEquals(1, source.reloadCount)
        assertEquals(listOf("O2"), candidateIds(store))
    }

    /** 驗證由讀取訂單到完成的每一步都有對應的意圖與輸出 */
    @Test
    fun send_選取候選_依序完成() = testStore(
        makeReducer = { OrderMergeReducer("O1", source, effects()) },
        runningEffects = setOf(OrderMergeEffectKey.OBSERVE_ORDERS),
    ) {
        // Given
        val orders = listOf(primary, secondary)
        edits.storeOrders(primary, secondary)
        val board = buildOrderMergeBoard(primary, orders, moment())
        send(Started)
        source.succeed(orders)
        receive(OrdersReceived(orders))
        receive(CandidatesBuilt(board)) {
            copy(board = board, content = OrderMergeContent.Loaded(board.sections("")))
        }

        // When
        send(OrderMergeIntent.CandidateTapped("O2")) { copy(loadingCandidateId = "O2") }

        // Then
        receive(SourcesLoaded(OrderMergeSources("O2", emptyList()))) {
            copy(isFinished = true, loadingCandidateId = null)
        }
        expectOutputs(OrderMergeOutput.SourcesSelected(OrderEditSeed.Merge("O1", "O2", emptyList())))
    }

    /**
     * 建立受測的副作用
     *
     * @return 副作用
     */
    private fun effects(): OrderMergeEffects = OrderMergeEffects(edits, clock, calendar)

    /**
     * 和 Store 相同的時間與曆法
     *
     * @return 時間與曆法
     */
    private fun moment(): LedgerMoment = LedgerMoment(
        now = clock.instant,
        calendarSettings = taipeiCalendar,
        calendar = checkNotNull(LedgerCalendar.from(taipeiCalendar.timeZoneId, taipeiCalendar.firstWeekday)),
    )

    /**
     * 以公開的工廠建立主訂單 `O1` 的 Store
     *
     * @return 新的 Store
     */
    private fun TestScope.makeStore(): MergeStore =
        makeOrderMergeStore(makeTestRuntime(reporter), "O1", source, edits, clock, calendar)

    /**
     * 建立 Store、保存來源訂單並讓查詢回報它們
     *
     * @param orders 全部訂單
     * @return 已經列出候選的 Store
     */
    private fun TestScope.openStore(vararg orders: LedgerOrder): MergeStore {
        edits.storeOrders(*orders)
        val store = makeStore()
        source.succeed(orders.toList())
        testScheduler.runCurrent()
        return store
    }

    /**
     * 建立停在挑選照片步驟的 Store：主訂單四張、副訂單三張
     *
     * @return 停在挑選步驟的 Store
     */
    private fun TestScope.openPhotoStep(): MergeStore {
        val store = openStore(primary, secondary)
        givePhotos(primary, "p1", "p2", "p3", "p4")
        givePhotos(secondary, "s1", "s2", "s3")
        store.send(OrderMergeIntent.CandidateTapped("O2"))
        testScheduler.runCurrent()
        return store
    }

    /**
     * 讓保存的訂單帶有照片
     *
     * @param order 訂單
     * @param hashes 照片雜湊
     */
    private fun givePhotos(order: LedgerOrder, vararg hashes: String) {
        edits.store(OrderSnapshot(order, hashes.map { PhotoRef(it, 1) }))
    }

    /**
     * 目前顯示的區段
     *
     * @param store 合併訂單的 Store
     * @return 候選區段
     */
    private fun sections(store: MergeStore): List<OrderMergeSection> =
        assertIs<OrderMergeContent.Loaded>(store.state.value.content).sections

    /**
     * 目前顯示的候選編號
     *
     * @param store 合併訂單的 Store
     * @return 訂單編號
     */
    private fun candidateIds(store: MergeStore): List<String> =
        sections(store).flatMap { section -> section.candidates.map { it.id } }

    /**
     * 取出唯一的完成輸出
     *
     * @param store 合併訂單的 Store
     * @return 完成輸出
     */
    private fun completion(store: MergeStore): OrderMergeOutput.SourcesSelected =
        assertIs<OrderMergeOutput.SourcesSelected>(store.takeOutputs().single())

    /**
     * 目前的挑選步驟
     *
     * @param store 合併訂單的 Store
     * @return 挑選步驟
     */
    private fun photoStep(store: MergeStore): OrderMergeStep.SelectPhotos =
        assertIs<OrderMergeStep.SelectPhotos>(store.state.value.step)

    /**
     * 目前勾選的照片位置
     *
     * @param store 合併訂單的 Store
     * @return 位置
     */
    private fun selected(store: MergeStore): List<Int> =
        photoStep(store).photos.indices.filter { photoStep(store).photos[it].isSelected }
}
