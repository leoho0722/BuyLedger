@file:OptIn(ExperimentalCoroutinesApi::class, LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.data.RecordingWriteBack.FinishedWrite
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupKind
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertTrue
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.async
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest

/** 測試 [LedgerWriter] 的順序、寫回掛勾、取消、排他區段與編輯前的讀取 */
class LedgerWriterTest {

    // spectra-scenario: shared-ledger-database / A write that changes the ledger
    /** 驗證寫入前先取得序號，寫入後先排好寫回，才讓變更序號前進 */
    @Test
    fun write_已接上掛勾_寫回排好之後變更序號才前進() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val writer = makeWriter(handle)
        val initialSequence = handle.changes.sequence.value
        val sequencesAtFinish = mutableListOf<Long>()
        val writeBack = RecordingWriteBack { sequencesAtFinish += handle.changes.sequence.value }
        writer.attachWriteBack(writeBack)
        val campaign = makeCampaign("C1", name = "New")

        // When
        makeCampaignRepository(handle, writer).saveCampaign(campaign, base = null).valueOrFail()

        // Then
        val operation = CampaignWriteBackOperation.Save(campaign.toRawCampaign())
        assertEquals(listOf(FinishedWrite(1, operation, WriteResultCode.WRITTEN)), writeBack.finishedWrites)
        assertEquals(listOf(initialSequence), sequencesAtFinish)
        assertEquals(initialSequence + 1, handle.changes.sequence.value)
    }

    /** 驗證同時送出的寫入依到達的順序執行，每一筆都排好寫回之後才開始下一筆 */
    @Test
    fun write_同時送出多筆_依到達的順序一次一筆() = runTest {
        // Given
        val writer = makeWriter(makeMemoryLedger().handle, scope = this)
        val events = mutableListOf<String>()
        writer.attachWriteBack(
            RecordingWriteBack(onBegin = { events += "begin $it" }, onFinish = { events += "finish $it" }),
        )

        // When
        for (index in 1..3) {
            launch {
                writer.write {
                    events += "write $index"
                    delay(timeMillis = 10)
                    events += "commit $index"
                    PersistenceResult.Success(LedgerCommit.unchanged(Unit))
                }
            }
        }
        testScheduler.advanceUntilIdle()

        // Then
        val expected = (1..3).flatMap { listOf("begin $it", "write $it", "commit $it", "finish $it") }
        assertEquals(expected, events)
    }

    // spectra-scenario: primary-store-switch / One write ends with an unexpected exception
    /** 驗證交易丟出一般例外或取消例外時，資料復原並回報失敗，下一筆照常寫入 */
    @Test
    fun write_交易丟出例外_回報失敗而且下一筆照常寫入() = runTest {
        for (error in listOf(IllegalStateException("error"), CancellationException("cancelled"))) {
            // Given
            val handle = makeMemoryLedger().handle
            val writer = makeWriter(handle)
            val writeBack = RecordingWriteBack()
            writer.attachWriteBack(writeBack)
            val initialSequence = handle.changes.sequence.value

            // When
            val failed = writer.write<Unit> {
                handle.write { database ->
                    OrderRecords(database).insert(makeOrder("A1"))
                    throw error
                }
            }
            val next = makeOrderRepository(handle, writer).createOrder(OrderInput(makeOrder("A2"), emptyList()))

            // Then
            assertIs<PersistenceFailure.SaveFailed>(failed.failureOrFail())
            assertEquals(OrderCreationOutcome.Created, next.valueOrFail())
            assertEquals(listOf("A2"), handle.orderIds())
            assertEquals(FinishedWrite(1, null, WriteResultCode.FAILED), writeBack.finishedWrites.first())
            assertEquals(WriteResultCode.WRITTEN, writeBack.finishedWrites.last().resultCode)
            assertEquals(initialSequence + 1, handle.changes.sequence.value)
        }
    }

    // spectra-scenario: primary-store-switch / The caller is cancelled
    /** 驗證等待途中取消呼叫端時，訂單仍寫入一次，呼叫端收到成功 */
    @Test
    fun write_等待途中取消呼叫端_仍寫入一次並收到結果() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val writer = makeWriter(handle, scope = this)
        val writeBack = RecordingWriteBack()
        writer.attachWriteBack(writeBack)
        val running = CompletableDeferred<Unit>()
        launch {
            writer.write {
                running.await()
                PersistenceResult.Success(LedgerCommit.unchanged(Unit))
            }
        }
        runCurrent()
        var result: PersistenceResult<OrderCreationOutcome>? = null
        val caller = launch {
            result = makeOrderRepository(handle, writer).createOrder(OrderInput(makeOrder("A0001"), emptyList()))
        }
        runCurrent()

        // When
        caller.cancel()
        running.complete(Unit)
        caller.join()

        // Then
        assertEquals(OrderCreationOutcome.Created, result?.valueOrFail())
        assertEquals(listOf("A0001"), handle.orderIds())
        assertEquals(
            listOf(WriteResultCode.REJECTED, WriteResultCode.WRITTEN),
            writeBack.finishedWrites.map { it.resultCode },
        )
    }

    // spectra-scenario: primary-store-switch / A write that changes nothing
    // spectra-scenario: shared-ledger-database / A write that is rejected
    /** 驗證編號已被使用時，寫回只推進序號而不重做，變更序號不變 */
    @Test
    fun write_被業務規則拒絕_只推進寫回的序號() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val writer = makeWriter(handle)
        val writeBack = RecordingWriteBack()
        writer.attachWriteBack(writeBack)
        val repository = makeOrderRepository(handle, writer)
        repository.createOrder(OrderInput(makeOrder("A0001"), emptyList())).valueOrFail()
        val initialSequence = handle.changes.sequence.value

        // When
        val order = makeOrder("A0001").copy(status = OrderStatus.DELIVERED)
        val result = repository.createOrder(OrderInput(order, emptyList())).valueOrFail()

        // Then
        assertEquals(OrderCreationOutcome.IdentifierCollision("A0001"), result)
        assertEquals(FinishedWrite(2, null, WriteResultCode.REJECTED), writeBack.finishedWrites.last())
        assertEquals(listOf(1L, 2L), writeBack.begunSequences)
        assertEquals(initialSequence, handle.changes.sequence.value)
    }

    // spectra-scenario: primary-store-switch / A write before the write-back is attached
    /** 驗證需要寫回而還沒接上掛勾時寫入失敗，資料庫不變；接上之後可以寫入 */
    @Test
    fun write_需要寫回而還沒接上_失敗而且資料庫不變() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val writer = makeWriter(handle)
        val repository = makeOrderRepository(handle, writer)
        val input = OrderInput(makeOrder("A1"), emptyList())

        // When
        val early = repository.createOrder(input)
        val idsBeforeAttaching = handle.orderIds()
        val writeBack = RecordingWriteBack()
        writer.attachWriteBack(writeBack)
        val attached = repository.createOrder(input)

        // Then
        assertIs<PersistenceFailure.SaveFailed>(early.failureOrFail())
        assertEquals(emptyList(), idsBeforeAttaching)
        assertEquals(OrderCreationOutcome.Created, attached.valueOrFail())
        assertEquals(listOf(1L), writeBack.begunSequences)
    }

    /** 驗證掛勾只能接一次，第二次回傳 `false` 並沿用第一個 */
    @Test
    fun attachWriteBack_已經接過_回傳false並沿用原本的() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val writer = makeWriter(handle)
        val first = RecordingWriteBack()
        val second = RecordingWriteBack()

        // When
        val attachments = listOf(writer.attachWriteBack(first), writer.attachWriteBack(second))
        makeCampaignRepository(handle, writer).saveCampaign(makeCampaign("C1"), base = null).valueOrFail()

        // Then
        assertEquals(listOf(true, false), attachments)
        assertEquals(1, first.finishedWrites.size)
        assertEquals(0, second.finishedWrites.size)
    }

    // spectra-scenario: primary-store-switch / Writing on Android
    /** 驗證平台不需要寫回時，沒有接上掛勾也能寫入，變更序號照常前進 */
    @Test
    fun write_平台不需要寫回_沒有掛勾也能寫入() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val repository = makeOrderRepository(handle, makeWriter(handle, WriteBackPolicy.NOT_USED))
        val initialSequence = handle.changes.sequence.value

        // When
        repository.createOrder(OrderInput(makeOrder("A1"), emptyList())).valueOrFail()

        // Then
        assertEquals(listOf("A1"), handle.orderIds())
        assertEquals(initialSequence + 1, handle.changes.sequence.value)
    }

    // spectra-scenario: primary-store-switch / Writing while the shared database is closed
    /** 驗證資料庫關閉之後的寫入回報無法使用，寫回不重做 */
    @Test
    fun write_資料庫已關閉_回報無法使用() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val writer = makeWriter(handle)
        val writeBack = RecordingWriteBack()
        writer.attachWriteBack(writeBack)
        handle.close()

        // When
        val result = makeOrderRepository(handle, writer).removeOrder("A1")

        // Then
        assertEquals(PersistenceFailure.DatabaseUnavailable, result.failureOrFail())
        assertEquals(listOf(FinishedWrite(1, null, WriteResultCode.FAILED)), writeBack.finishedWrites)
    }

    /** 驗證排他區段等進行中的寫入結束才開始，執行期間新的寫入等待 */
    @Test
    fun runExclusive_前後都有寫入_依序執行() = runTest {
        // Given
        val writer = makeWriter(makeMemoryLedger().handle, WriteBackPolicy.NOT_USED, scope = this)
        val events = mutableListOf<String>()
        val running = CompletableDeferred<Unit>()
        val exclusive = CompletableDeferred<Unit>()
        launch {
            writer.write {
                running.await()
                events += "first write"
                PersistenceResult.Success(LedgerCommit.unchanged(Unit))
            }
        }
        launch {
            writer.runExclusive(
                work {
                    events += "section begins"
                    exclusive.await()
                    events += "section ends"
                },
            )
        }
        launch {
            writer.write {
                events += "second write"
                PersistenceResult.Success(LedgerCommit.unchanged(Unit))
            }
        }

        // When
        runCurrent()
        val eventsBeforeFirstWrite = events.toList()
        running.complete(Unit)
        runCurrent()
        val eventsInSection = events.toList()
        exclusive.complete(Unit)
        testScheduler.advanceUntilIdle()

        // Then
        assertEquals(emptyList(), eventsBeforeFirstWrite)
        assertEquals(listOf("first write", "section begins"), eventsInSection)
        assertEquals(listOf("first write", "section begins", "section ends", "second write"), events)
    }

    /** 驗證排他區段的工作丟出一般錯誤或取消時，鎖會放開，之後的寫入照常 */
    @Test
    fun runExclusive_工作丟出錯誤_之後的寫入照常() = runTest {
        for (error in listOf(IllegalStateException("error"), CancellationException("cancelled"))) {
            // Given
            val handle = makeMemoryLedger().handle
            val writer = makeWriter(handle, WriteBackPolicy.NOT_USED)

            // When
            writer.runExclusive(work { throw error })
            makeOrderRepository(handle, writer).createOrder(OrderInput(makeOrder("A1"), emptyList())).valueOrFail()

            // Then
            assertEquals(listOf("A1"), handle.orderIds())
        }
    }

    // spectra-scenario: primary-store-switch / The caller of an exclusive section is cancelled
    /** 驗證等待途中取消呼叫端時，排他區段仍執行並放開鎖，下一筆寫入照常 */
    @Test
    fun runExclusive_等待途中取消呼叫端_仍執行並放開鎖() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val writer = makeWriter(handle, WriteBackPolicy.NOT_USED, scope = this)
        val running = CompletableDeferred<Unit>()
        launch {
            writer.write {
                running.await()
                PersistenceResult.Success(LedgerCommit.unchanged(Unit))
            }
        }
        runCurrent()
        var hasRun = false
        var hasReturned = false
        val caller = launch {
            writer.runExclusive(work { hasRun = true })
            hasReturned = true
        }
        runCurrent()

        // When
        caller.cancel()
        val hasRunBeforeWriteFinished = hasRun
        running.complete(Unit)
        caller.join()
        makeOrderRepository(handle, writer).createOrder(OrderInput(makeOrder("A1"), emptyList())).valueOrFail()

        // Then
        assertFalse(hasRunBeforeWriteFinished)
        assertTrue(hasRun)
        assertTrue(hasReturned)
        assertEquals(listOf("A1"), handle.orderIds())
    }

    /** 驗證編輯前的讀取等先前送出的寫入結束，讀得到它們，而且不呼叫寫回掛勾 */
    @Test
    fun readAfterWrites_前面還有寫入_讀到寫入後的內容() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val writer = makeWriter(handle, scope = this)
        val writeBack = RecordingWriteBack()
        writer.attachWriteBack(writeBack)
        val campaigns = makeCampaignRepository(handle, writer)
        val catalog = makeLookupRepository(handle, NameCollator { lhs, rhs -> lhs.compareTo(rhs) }, writer)
        val orders = makeOrderRepository(handle, writer)
        orders.createOrder(OrderInput(makeOrder("A1"), emptyList())).valueOrFail()
        val running = CompletableDeferred<Unit>()
        launch {
            writer.write {
                running.await()
                PersistenceResult.Success(LedgerCommit.unchanged(Unit))
            }
        }
        val campaign = makeCampaign("C1", name = "New")
        launch { orders.updateStatus(listOf(SeenOrder("A1", OrderStatus.CONFIRMED)), OrderStatus.DELIVERED) }
        launch { campaigns.saveCampaign(campaign, base = null) }
        launch { catalog.addItem(LookupKind.CATEGORY, LookupItemAddition("Tea", PaymentMethodFlags(false, false))) }

        // When
        val fetchedCampaigns = async { campaigns.fetchCurrentCampaigns() }
        val fetchedCatalog = async { catalog.fetchCurrentCatalog() }
        val fetchedOrder = async { orders.fetchCurrentOrder("A1") }
        runCurrent()
        val hasReadBeforeWrites = listOf(fetchedCampaigns, fetchedCatalog, fetchedOrder).any { it.isCompleted }
        running.complete(Unit)

        // Then
        assertEquals(listOf(campaign), fetchedCampaigns.await().valueOrFail())
        assertEquals(listOf("Tea"), fetchedCatalog.await().catalog.categories)
        assertEquals(OrderStatus.DELIVERED, fetchedOrder.await().valueOrFail()?.order?.status)
        assertFalse(hasReadBeforeWrites)
        assertEquals(5, writeBack.finishedWrites.size)
    }

    /** 驗證等待途中取消編輯前的讀取時，鎖不會被占住，之後的寫入照常 */
    @Test
    fun readAfterWrites_等待途中取消_之後的寫入照常() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val writer = makeWriter(handle, WriteBackPolicy.NOT_USED, scope = this)
        val running = CompletableDeferred<Unit>()
        launch {
            writer.write {
                running.await()
                PersistenceResult.Success(LedgerCommit.unchanged(Unit))
            }
        }
        var hasRead = false
        val reader = launch { writer.readAfterWrites { hasRead = true } }
        runCurrent()

        // When
        reader.cancel()
        running.complete(Unit)
        makeOrderRepository(handle, writer).createOrder(OrderInput(makeOrder("A1"), emptyList())).valueOrFail()

        // Then
        assertFalse(hasRead)
        assertEquals(listOf("A1"), handle.orderIds())
    }

    /**
     * 建立測試用的寫入器
     *
     * @param handle 資料庫連線
     * @param policy 是否一定要接上寫回掛勾
     * @param scope 傳入時以它的虛擬時間執行，順序才固定
     * @return 新的 [LedgerWriter]
     */
    private fun makeWriter(
        handle: DatabaseHandle,
        policy: WriteBackPolicy = WriteBackPolicy.REQUIRED,
        scope: TestScope? = null,
    ): LedgerWriter = makeLedgerWriter(
        handle = handle,
        writeBackPolicy = policy,
        dispatcher = scope?.let { StandardTestDispatcher(it.testScheduler) } ?: Dispatchers.Default,
    )

    /**
     * 把函式包成排他區段的工作
     *
     * @param block 要執行的工作
     * @return 執行 [block] 的 [ExclusiveWork]
     */
    private fun work(block: suspend () -> Unit): ExclusiveWork = object : ExclusiveWork {
        override suspend fun run() = block()
    }

    /**
     * 讀出全部訂單的編號
     *
     * @return 訂單編號，依 [OrderRepository.fetchOrders] 的順序
     */
    private suspend fun DatabaseHandle.orderIds(): List<String> =
        makeOrderRepository(this).fetchOrders().valueOrFail().map { it.id }
}
