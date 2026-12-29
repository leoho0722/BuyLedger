@file:OptIn(ExperimentalCoroutinesApi::class, LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.Job
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.cancel
import kotlinx.coroutines.job
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertNotSame
import kotlin.test.assertSame
import kotlin.time.Clock

/** 查詢的熱來源的單元測試；讀寫與讀取都在虛擬時間上執行 */
class LedgerQueryTest {

    // spectra-scenario: shared-ledger-database / Two subscribers
    /** 驗證兩個訂閱者共用同一次讀取，新增訂單之後只再讀一次，兩邊都收到新訂單 */
    @Test
    fun results_兩個訂閱者_只讀一次而且都收到新訂單() = runTest {
        // Given
        val ledger = makeQueryLedger()
        var loadCount = 0
        val query = LedgerQuery(ledger.handle.changes, backgroundScope) {
            loadCount += 1
            ledger.orders.fetchOrders()
        }
        val first = subscribe(query)
        val second = subscribe(query)
        runCurrent()

        // When
        ledger.create("A1")
        runCurrent()

        // Then
        assertEquals(2, loadCount)
        assertEquals(listOf(emptyList(), listOf("A1")), first.orderIds())
        assertEquals(listOf(emptyList(), listOf("A1")), second.orderIds())
        assertSame(first.results.last(), second.results.last())
    }

    /** 驗證其他訂閱者還在時加入的訂閱者立刻收到最新的結果，不另外讀取 */
    @Test
    fun results_已有訂閱者時加入_立刻收到最新的結果() = runTest {
        // Given
        val ledger = makeQueryLedger()
        var loadCount = 0
        val query = LedgerQuery(ledger.handle.changes, backgroundScope) {
            loadCount += 1
            ledger.orders.fetchOrders()
        }
        val first = subscribe(query)
        runCurrent()
        ledger.create("A1")
        runCurrent()

        // When
        val second = subscribe(query)
        runCurrent()

        // Then
        assertEquals(2, loadCount)
        assertSame(first.results.last(), second.results.single())
    }

    /** 驗證其他訂閱者還在、下一次讀取進行中時加入的訂閱者立刻收到目前最新的結果，讀完再收到新的 */
    @Test
    fun results_讀取途中有人加入_立刻收到最新的結果() = runTest {
        // Given
        val ledger = makeQueryLedger()
        val gate = CompletableDeferred<Unit>()
        var loadCount = 0
        val query = LedgerQuery(ledger.handle.changes, backgroundScope) {
            loadCount += 1
            val isHeld = loadCount == 2
            val content = ledger.orders.fetchOrders()
            if (isHeld) gate.await()
            content
        }
        subscribe(query)
        runCurrent()
        ledger.create("A1")
        runCurrent()

        // When
        val second = subscribe(query)
        runCurrent()
        val resultsBeforeReadEnds = second.orderIds()
        gate.complete(Unit)
        runCurrent()

        // Then
        assertEquals(listOf(emptyList<String>()), resultsBeforeReadEnds)
        assertEquals(listOf(emptyList(), listOf("A1")), second.orderIds())
        assertEquals(2, loadCount)
    }

    /** 驗證第一次讀取進行中有人加入、該次讀取之後失敗時，兩個訂閱者都收到這次失敗，而且只讀一次 */
    @Test
    fun results_第一次讀取途中有人加入後讀取失敗_兩邊都收到失敗() = runTest {
        // Given
        val ledger = makeQueryLedger()
        val gate = CompletableDeferred<Unit>()
        var loadCount = 0
        val query = LedgerQuery<List<LedgerOrder>>(ledger.handle.changes, backgroundScope) {
            loadCount += 1
            gate.await()
            PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        }
        val first = subscribe(query)
        runCurrent()

        // When
        val second = subscribe(query)
        runCurrent()
        gate.complete(Unit)
        runCurrent()

        // Then
        assertEquals(1, loadCount)
        assertEquals(
            PersistenceFailure.DatabaseUnavailable,
            first.results
                .single()
                .content
                .failureOrFail(),
        )
        assertSame(first.results.single(), second.results.single())
    }

    // spectra-scenario: shared-ledger-database / Joining after a failed read
    /** 驗證其他訂閱者還在、最新的結果是失敗時，加入的訂閱者不收到那次失敗，而是再讀一次的結果 */
    @Test
    fun results_最新結果是失敗時加入_略過失敗並再讀一次() = runTest {
        // Given
        val ledger = makeQueryLedger()
        ledger.create("A1")
        var loadCount = 0
        val query = LedgerQuery(ledger.handle.changes, backgroundScope) {
            loadCount += 1
            if (loadCount == 1) {
                PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
            } else {
                ledger.orders.fetchOrders()
            }
        }
        val first = subscribe(query)
        runCurrent()

        // When
        val second = subscribe(query)
        runCurrent()

        // Then
        assertEquals(2, loadCount)
        assertEquals(
            PersistenceFailure.DatabaseUnavailable,
            first.results
                .first()
                .content
                .failureOrFail(),
        )
        assertEquals(listOf(listOf("A1")), second.orderIds())
        assertSame(first.results.last(), second.results.single())
    }

    /** 驗證加入時略過舊的失敗，再讀一次仍失敗時收到新的失敗 */
    @Test
    fun results_最新結果是失敗時加入且再讀仍失敗_收到新的失敗() = runTest {
        // Given
        val ledger = makeQueryLedger()
        var loadCount = 0
        val query = LedgerQuery(ledger.handle.changes, backgroundScope) {
            loadCount += 1
            PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        }
        val first = subscribe(query)
        runCurrent()

        // When
        val second = subscribe(query)
        runCurrent()

        // Then
        assertEquals(2, loadCount)
        assertNotSame(first.results.first(), second.results.single())
        assertEquals(
            PersistenceFailure.DatabaseUnavailable,
            second.results
                .single()
                .content
                .failureOrFail(),
        )
    }

    // spectra-scenario: shared-ledger-database / Several changes during one read
    /** 驗證讀取進行中的多次變更合併成下一次讀取，每份結果帶有它讀取之前的變更序號 */
    @Test
    fun results_讀取途中多次變更_合併成下一次讀取() = runTest {
        // Given
        val ledger = makeQueryLedger()
        val gate = CompletableDeferred<Unit>()
        var loadCount = 0
        val query = LedgerQuery(ledger.handle.changes, backgroundScope) {
            loadCount += 1
            val content = ledger.orders.fetchOrders()
            gate.await()
            content
        }
        val initialSequence = ledger.handle.changes.sequence.value
        val subscriber = subscribe(query)
        runCurrent()

        // When
        listOf("A1", "A2", "A3").forEach { ledger.create(it) }
        runCurrent()
        gate.complete(Unit)
        runCurrent()

        // Then
        assertEquals(2, loadCount)
        assertEquals(listOf(emptyList(), listOf("A1", "A2", "A3")), subscriber.orderIds())
        assertEquals(listOf(initialSequence, initialSequence + 3), subscriber.results.map { it.changeSequence })
    }

    /** 驗證訂閱者還在處理上一份時讀到的多份結果只留最新一份，不逐份送出過時的清單 */
    @Test
    fun results_訂閱者來不及處理_只再收到最新的結果() = runTest {
        // Given
        val ledger = makeQueryLedger()
        val gate = CompletableDeferred<Unit>()
        val query = LedgerQuery(ledger.handle.changes, backgroundScope) { ledger.orders.fetchOrders() }
        val received = mutableListOf<List<String>>()
        backgroundScope.launch {
            query.results.collect {
                received += it.orderIds()
                gate.await()
            }
        }
        runCurrent()

        // When
        listOf("A1", "A2", "A3").forEach {
            ledger.create(it)
            runCurrent()
        }
        gate.complete(Unit)
        runCurrent()

        // Then
        assertEquals(listOf(emptyList(), listOf("A1", "A2", "A3")), received)
    }

    // spectra-scenario: shared-ledger-database / A read fails unexpectedly
    /** 驗證讀取丟出一般例外或不是自己取消的取消例外時送出 `FetchFailed`，要求重試之後照常讀取 */
    @Test
    fun results_讀取丟出未預期的例外_送出失敗值而且來源繼續() = runTest {
        // Given
        val ledger = makeQueryLedger()
        ledger.create("A1")
        for (error in listOf(IllegalStateException("error"), CancellationException("cancelled"))) {
            var shouldFail = true
            val query = LedgerQuery(ledger.handle.changes, backgroundScope) {
                if (shouldFail) {
                    shouldFail = false
                    throw error
                }
                ledger.orders.fetchOrders()
            }
            val subscriber = subscribe(query)
            runCurrent()

            // When
            query.reload()
            runCurrent()

            // Then
            val failure = subscriber.results
                .first()
                .content
                .failureOrFail()
            assertEquals(error.message, assertIs<PersistenceFailure.FetchFailed>(failure).cause.message)
            assertEquals(listOf("A1"), subscriber.results.last().orderIds())
            subscriber.job.cancel()
        }
    }

    /** 驗證讀取回傳失敗結果時原樣送出，之後帳本變更仍會重新讀取 */
    @Test
    fun results_讀取回傳失敗_來源繼續並在變更後重讀() = runTest {
        // Given
        val ledger = makeQueryLedger()
        var shouldFail = true
        val query = LedgerQuery(ledger.handle.changes, backgroundScope) {
            if (shouldFail) {
                shouldFail = false
                PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
            } else {
                ledger.orders.fetchOrders()
            }
        }
        val subscriber = subscribe(query)
        runCurrent()

        // When
        ledger.create("A1")
        runCurrent()

        // Then
        assertEquals(
            PersistenceFailure.DatabaseUnavailable,
            subscriber.results
                .first()
                .content
                .failureOrFail(),
        )
        assertEquals(listOf("A1"), subscriber.results.last().orderIds())
    }

    // spectra-scenario: shared-ledger-database / A subscriber that cannot keep up
    /** 驗證訂閱者來不及處理時，讀到內容之後又讀取失敗只會收到失敗，重試後收到最新的內容 */
    @Test
    fun results_訂閱者來不及處理時成功後失敗_收到失敗並可重試() = runTest {
        // Given
        val ledger = makeQueryLedger()
        val gate = CompletableDeferred<Unit>()
        var shouldFail = false
        val query = LedgerQuery(ledger.handle.changes, backgroundScope) {
            if (shouldFail) {
                PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
            } else {
                ledger.orders.fetchOrders()
            }
        }
        val received = mutableListOf<PersistenceResult<List<LedgerOrder>>>()
        backgroundScope.launch {
            query.results.collect {
                received += it.content
                gate.await()
            }
        }
        runCurrent()

        // When
        ledger.create("A1")
        runCurrent()
        shouldFail = true
        ledger.create("A2")
        runCurrent()
        gate.complete(Unit)
        runCurrent()
        shouldFail = false
        query.reload()
        runCurrent()

        // Then
        assertEquals(3, received.size)
        assertEquals(PersistenceFailure.DatabaseUnavailable, received[1].failureOrFail())
        assertEquals(listOf("A1", "A2"), received[2].valueOrFail().map { it.id })
    }

    /** 驗證帳本沒有變更時，`reload` 仍讓來源重新讀取一次 */
    @Test
    fun reload_帳本沒有變更_重新讀取一次() = runTest {
        // Given
        val ledger = makeQueryLedger()
        var loadCount = 0
        val query = LedgerQuery(ledger.handle.changes, backgroundScope) {
            loadCount += 1
            ledger.orders.fetchOrders()
        }
        val subscriber = subscribe(query)
        runCurrent()

        // When
        query.reload()
        runCurrent()

        // Then
        assertEquals(2, loadCount)
        assertEquals(2, subscriber.results.size)
    }

    // spectra-scenario: shared-ledger-database / Returning to the foreground after a failed read
    /** 驗證最近一次讀取失敗時 `reloadAfterFailure` 再讀一次而收到內容，已經讀到內容時不再讀取 */
    @Test
    fun reloadAfterFailure_重讀失敗後_補讀一次而且之後不再讀取() = runTest {
        // Given
        val ledger = makeQueryLedger()
        var loadCount = 0
        val query = LedgerQuery(ledger.handle.changes, backgroundScope) {
            loadCount += 1
            if (loadCount == 2) {
                PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
            } else {
                ledger.orders.fetchOrders()
            }
        }
        val subscriber = subscribe(query)
        runCurrent()
        ledger.create("A1")
        runCurrent()

        // When
        query.reloadAfterFailure()
        runCurrent()
        query.reloadAfterFailure()
        runCurrent()

        // Then
        assertEquals(3, loadCount)
        assertEquals(3, subscriber.results.size)
        assertEquals(listOf("A1"), subscriber.results.last().orderIds())
    }

    /** 驗證內容不完整的成功結果也會補讀 */
    @Test
    fun reloadAfterFailure_內容不完整_再讀一次() = runTest {
        // Given
        val ledger = makeQueryLedger()
        val query = LedgerQuery(ledger.handle.changes, backgroundScope, isComplete = { it.isNotEmpty() }) {
            ledger.orders.fetchOrders()
        }
        val subscriber = subscribe(query)
        runCurrent()

        // When
        query.reloadAfterFailure()
        runCurrent()

        // Then
        assertEquals(2, subscriber.results.size)
    }

    // spectra-scenario: shared-ledger-database / Subscribing again later
    /** 驗證訂閱者都離開後不再讀取，下一個訂閱者收到的第一份結果含有期間新增的訂單 */
    @Test
    fun results_訂閱者離開後新增訂單再訂閱_第一份結果含有新訂單() = runTest {
        // Given
        val ledger = makeQueryLedger()
        var loadCount = 0
        val query = LedgerQuery(ledger.handle.changes, backgroundScope) {
            loadCount += 1
            ledger.orders.fetchOrders()
        }
        val first = subscribe(query)
        runCurrent()
        first.job.cancel()
        runCurrent()
        ledger.create("A1")
        runCurrent()
        val loadsWithoutSubscribers = loadCount

        // When
        val second = subscribe(query)
        runCurrent()

        // Then
        assertEquals(1, loadsWithoutSubscribers)
        assertEquals(listOf(listOf("A1")), second.orderIds())
    }

    /** 驗證訂閱者都離開後保留的結果被丟掉，帳本沒有變更時下一個訂閱者也是重新讀取的結果 */
    @Test
    fun results_訂閱者都離開後再訂閱_不送出保留的結果() = runTest {
        // Given
        val ledger = makeQueryLedger()
        var loadCount = 0
        val query = LedgerQuery(ledger.handle.changes, backgroundScope) {
            loadCount += 1
            ledger.orders.fetchOrders()
        }
        val first = subscribe(query)
        runCurrent()
        first.job.cancel()
        runCurrent()

        // When
        val second = subscribe(query)
        runCurrent()

        // Then
        assertEquals(2, loadCount)
        assertNotSame(first.results.single(), second.results.single())
    }

    /** 驗證最後一個訂閱者在讀取途中離開、馬上又有人訂閱時，不送出變更之前的結果，緩衝裡的變更也不在離開後讀取 */
    @Test
    fun results_讀取途中離開又立刻訂閱_不送出過時的結果() = runTest {
        // Given
        val ledger = makeQueryLedger()
        val gate = CompletableDeferred<Unit>()
        var loadCount = 0
        val query = LedgerQuery(ledger.handle.changes, backgroundScope) {
            loadCount += 1
            val isHeld = loadCount == 2
            val content = ledger.orders.fetchOrders()
            // 和正式的讀取相同，進行中的讀取不受取消影響
            if (isHeld) withContext(NonCancellable) { gate.await() }
            content
        }
        val first = subscribe(query)
        runCurrent()
        ledger.create("A1")
        runCurrent()
        ledger.create("A2")
        runCurrent()
        first.job.cancel()
        runCurrent()

        // When
        val second = subscribe(query)
        runCurrent()
        val third = subscribe(query)
        runCurrent()
        val resultsBeforeReadEnds = second.results + third.results
        gate.complete(Unit)
        runCurrent()

        // Then
        assertEquals(emptyList(), resultsBeforeReadEnds)
        assertEquals(listOf(listOf("A1", "A2")), second.orderIds())
        assertEquals(listOf(listOf("A1", "A2")), third.orderIds())
        assertEquals(3, loadCount)
    }

    /** 驗證來源的範圍取消之後，帳本變更與要求重試都不再讀取 */
    @Test
    fun results_範圍取消後_不再讀取() = runTest {
        // Given
        val ledger = makeQueryLedger()
        val sourceScope = makeSourceScope()
        var loadCount = 0
        val query = LedgerQuery(ledger.handle.changes, sourceScope) {
            loadCount += 1
            ledger.orders.fetchOrders()
        }
        val subscriber = subscribe(query)
        runCurrent()

        // When
        sourceScope.cancel()
        runCurrent()
        ledger.create("A1")
        query.reload()
        runCurrent()

        // Then
        assertEquals(1, loadCount)
        assertEquals(1, subscriber.results.size)
    }

    /** 驗證讀取等待中被自己的範圍取消時不送出失敗值 */
    @Test
    fun results_讀取等待中範圍取消_不送出失敗值() = runTest {
        // Given
        val ledger = makeQueryLedger()
        val sourceScope = makeSourceScope()
        val never = CompletableDeferred<Unit>()
        var loadCount = 0
        val query = LedgerQuery(ledger.handle.changes, sourceScope) {
            loadCount += 1
            never.await()
            ledger.orders.fetchOrders()
        }
        val subscriber = subscribe(query)
        runCurrent()

        // When
        sourceScope.cancel()
        runCurrent()

        // Then
        assertEquals(1, loadCount)
        assertEquals(emptyList(), subscriber.results)
    }

    /**
     * 建立記憶體中的帳本，讀寫都在虛擬時間上執行
     *
     * @return 已開啟的資料庫與它的訂單 repository
     */
    private suspend fun TestScope.makeQueryLedger(): QueryLedger {
        val dispatcher = StandardTestDispatcher(testScheduler)
        val handle = DatabaseHandle(memoryDriverFactory(), Clock.System, dispatcher)
        val temporary = TemporaryLedger()
        assertEquals(CreateDatabaseResult.Created, handle.create(temporary.location))
        // 記憶體的連線不使用目錄
        temporary.delete()
        val writer = makeLedgerWriter(handle, dispatcher)
        return QueryLedger(handle, OrderRepository(handle, writer))
    }

    /**
     * 可以單獨取消的範圍，測試結束時跟著背景工作一起取消
     *
     * @return 虛擬時間上的新範圍
     */
    private fun TestScope.makeSourceScope(): CoroutineScope {
        val context = backgroundScope.coroutineContext
        return CoroutineScope(context + Job(context.job))
    }

    /**
     * 在背景訂閱 [source]，依序記下收到的結果
     *
     * @param source 要訂閱的查詢
     * @return 收到的結果與訂閱的工作
     */
    private fun TestScope.subscribe(source: LedgerQuerySource<List<LedgerOrder>>): Subscriber {
        val results = mutableListOf<LedgerQueryResult<List<LedgerOrder>>>()
        val job = backgroundScope.launch { source.results.collect { results += it } }
        return Subscriber(results, job)
    }

    /**
     * 取出讀到的訂單編號
     *
     * @return 成功結果裡的訂單編號；結果是失敗時測試失敗
     */
    private fun LedgerQueryResult<List<LedgerOrder>>.orderIds(): List<String> = content.valueOrFail().map { it.id }

    /**
     * 測試的帳本
     *
     * @property handle 已開啟的資料庫
     * @property orders 訂單的讀寫
     */
    private class QueryLedger(val handle: DatabaseHandle, val orders: OrderRepository) {

        /**
         * 新增一筆沒有照片的訂單
         *
         * @param id 訂單編號
         */
        suspend fun create(id: String) {
            orders.createOrder(OrderInput(makeOrder(id), photos = emptyList())).valueOrFail()
        }
    }

    /**
     * 一個訂閱者
     *
     * @property results 依序收到的結果
     * @property job 訂閱的工作，取消就是離開
     */
    private inner class Subscriber(val results: List<LedgerQueryResult<List<LedgerOrder>>>, val job: Job) {

        /**
         * 取出每份結果讀到的訂單編號
         *
         * @return 依收到的順序，每份結果一個清單
         */
        fun orderIds(): List<List<String>> = results.map { it.orderIds() }
    }
}
