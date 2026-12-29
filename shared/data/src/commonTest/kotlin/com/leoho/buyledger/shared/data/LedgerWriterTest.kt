@file:OptIn(ExperimentalCoroutinesApi::class, LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupKind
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
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs

/** 測試 [LedgerWriter] 的順序、變更序號、取消與編輯前的讀取 */
class LedgerWriterTest {

    // spectra-scenario: shared-ledger-database / A write that changes the ledger
    /** 驗證寫入提交之後變更序號才前進，下一筆寫入開始時已經前進 */
    @Test
    fun write_真的寫入_下一筆開始前變更序號已前進() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val writer = makeWriter(handle, scope = this)
        val initialSequence = handle.changes.sequence.value
        val sequences = mutableListOf<Long>()

        // When
        repeat(2) {
            launch {
                writer.write {
                    sequences += handle.changes.sequence.value
                    PersistenceResult.Success(LedgerCommit.written(Unit))
                }
            }
        }
        testScheduler.advanceUntilIdle()

        // Then
        assertEquals(listOf(initialSequence, initialSequence + 1), sequences)
        assertEquals(initialSequence + 2, handle.changes.sequence.value)
    }

    // spectra-scenario: primary-store-switch / Two concurrent writes from different callers
    /** 驗證同時送出的寫入依到達的順序執行，前一筆提交之後才開始下一筆 */
    @Test
    fun write_同時送出多筆_依到達的順序一次一筆() = runTest {
        // Given
        val writer = makeWriter(makeMemoryLedger().handle, scope = this)
        val events = mutableListOf<String>()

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
        assertEquals((1..3).flatMap { listOf("write $it", "commit $it") }, events)
    }

    // spectra-scenario: primary-store-switch / One write ends with an unexpected exception
    /** 驗證交易丟出一般例外或取消例外時，資料復原並回報失敗，下一筆照常寫入 */
    @Test
    fun write_交易丟出例外_回報失敗而且下一筆照常寫入() = runTest {
        for (error in listOf(IllegalStateException("error"), CancellationException("cancelled"))) {
            // Given
            val handle = makeMemoryLedger().handle
            val writer = makeWriter(handle)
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
            assertEquals(initialSequence + 1, handle.changes.sequence.value)
        }
    }

    // spectra-scenario: swift-export-interop / A ledger write is cancelled
    // spectra-scenario: primary-store-switch / The caller is cancelled
    /** 驗證等待途中取消呼叫端時，訂單仍寫入一次，呼叫端收到成功 */
    @Test
    fun write_等待途中取消呼叫端_仍寫入一次並收到結果() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val writer = makeWriter(handle, scope = this)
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
    }

    // spectra-scenario: primary-store-switch / A write that changes nothing
    // spectra-scenario: shared-ledger-database / A write that is rejected
    /** 驗證編號已被使用時收到編號已被使用，變更序號不變 */
    @Test
    fun write_被業務規則拒絕_變更序號不變() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val writer = makeWriter(handle)
        val repository = makeOrderRepository(handle, writer)
        repository.createOrder(OrderInput(makeOrder("A0001"), emptyList())).valueOrFail()
        val initialSequence = handle.changes.sequence.value

        // When
        val order = makeOrder("A0001").copy(status = OrderStatus.DELIVERED)
        val result = repository.createOrder(OrderInput(order, emptyList())).valueOrFail()

        // Then
        assertEquals(OrderCreationOutcome.IdentifierCollision("A0001"), result)
        assertEquals(initialSequence, handle.changes.sequence.value)
    }

    // spectra-scenario: primary-store-switch / Writing while the shared database is closed
    /** 驗證資料庫關閉之後的寫入回報無法使用 */
    @Test
    fun write_資料庫已關閉_回報無法使用() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val writer = makeWriter(handle)
        handle.close()

        // When
        val result = makeOrderRepository(handle, writer).removeOrder("A1")

        // Then
        assertEquals(PersistenceFailure.DatabaseUnavailable, result.failureOrFail())
    }

    /** 驗證編輯前的讀取等先前送出的寫入結束，讀得到它們 */
    @Test
    fun readAfterWrites_前面還有寫入_讀到寫入後的內容() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val writer = makeWriter(handle, scope = this)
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
        assertEquals(
            OrderStatus.DELIVERED,
            fetchedOrder
                .await()
                .valueOrFail()
                ?.order
                ?.status,
        )
        assertFalse(hasReadBeforeWrites)
    }

    /** 驗證等待途中取消編輯前的讀取時，鎖不會被占住，之後的寫入照常 */
    @Test
    fun readAfterWrites_等待途中取消_之後的寫入照常() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val writer = makeWriter(handle, scope = this)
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
     * @param scope 傳入時以它的虛擬時間執行，順序才固定
     * @return 新的 [LedgerWriter]
     */
    private fun makeWriter(handle: DatabaseHandle, scope: TestScope? = null): LedgerWriter = makeLedgerWriter(
        handle = handle,
        dispatcher = scope?.let { StandardTestDispatcher(it.testScheduler) } ?: Dispatchers.Default,
    )

    /**
     * 讀出全部訂單的編號
     *
     * @return 訂單編號，依 [OrderRepository.fetchOrders] 的順序
     */
    private suspend fun DatabaseHandle.orderIds(): List<String> =
        makeOrderRepository(this).fetchOrders().valueOrFail().map { it.id }
}
