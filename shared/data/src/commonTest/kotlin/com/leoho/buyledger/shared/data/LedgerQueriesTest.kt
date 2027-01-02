@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupKind
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant

/** 每一種帳本查詢接到對應讀取的單元測試；重新讀取與訂閱的規則由 `LedgerQueryTest` 驗證 */
class LedgerQueriesTest {

    /** 資料庫暫時不能讀取 */
    private val failure = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)

    /** 驗證四種查詢各自讀到自己的內容 */
    @Test
    fun makeLedgerQueries_各有一筆資料_各自讀到自己的內容() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val orders = makeOrderRepository(handle)
        val campaigns = makeCampaignRepository(handle)
        val lookups = makeLookupRepository(handle, NameCollator { lhs, rhs -> lhs.compareTo(rhs) })
        val noFlags = PaymentMethodFlags(isCardless = false, isBankTransfer = false)
        val link = CampaignReminderLink("C1", "event", Instant.fromEpochMilliseconds(1_700_000_000_000))
        orders.createOrder(OrderInput(makeOrder("A1"), photos = emptyList())).valueOrFail()
        campaigns.saveCampaign(makeCampaign("C1", name = "四月團"), base = null).valueOrFail()
        campaigns.saveReminderLink(link).valueOrFail()
        lookups.addItem(LookupKind.CATEGORY, LookupItemAddition("服飾", noFlags)).valueOrFail()

        // When
        val queries = makeLedgerQueries(
            changes = handle.changes,
            scope = backgroundScope,
            loader = makeLedgerQueryLoader(orders, campaigns, lookups),
        )

        // Then
        assertEquals(listOf("A1"), queries.orders.firstContent().map { it.id })
        assertEquals(listOf("四月團"), queries.campaigns.firstContent().map { it.name })
        assertEquals(
            listOf("服飾"),
            queries.lookups
                .firstContent()
                .catalog.categories,
        )
        assertEquals(mapOf("C1" to link), queries.reminderLinks.firstContent())
    }

    // spectra-scenario: shared-ledger-database / Returning to the foreground after a failed read
    /** 驗證主檔只有一種讀取失敗也會補讀，其他查詢不讀取，補讀成功後不再讀取 */
    @Test
    fun reloadAfterFailures_付款方式讀取失敗_只補讀主檔() = runTest {
        // Given
        val handle = makeMemoryLedger(StandardTestDispatcher(testScheduler)).handle
        val loader = PartialLookupLoader(
            makeLedgerQueryLoader(
                makeOrderRepository(handle),
                makeCampaignRepository(handle),
                makeLookupRepository(handle, NameCollator { lhs, rhs -> lhs.compareTo(rhs) }),
            ),
        )
        val queries = makeLedgerQueries(handle.changes, backgroundScope, loader)
        val completeness = mutableListOf<Boolean>()
        backgroundScope.launch { queries.orders.results.collect {} }
        backgroundScope.launch {
            queries.lookups.results.collect {
                completeness += it.content
                    .valueOrFail()
                    .failures
                    .isEmpty()
            }
        }
        runCurrent()

        // When
        queries.reloadAfterFailures()
        runCurrent()
        val completenessAfterReload = completeness.toList()
        queries.reloadAfterFailures()
        runCurrent()

        // Then
        assertEquals(listOf(false, true), completenessAfterReload)
        assertEquals(completenessAfterReload, completeness)
        assertEquals(2, loader.lookupLoadCount)
        assertEquals(1, loader.orderLoadCount)
    }

    /** 驗證四種查詢的讀取都失敗過時，每一種各補讀一次並收到內容 */
    @Test
    fun reloadAfterFailures_四種查詢都失敗過_各補讀一次() = runTest {
        // Given
        val handle = makeMemoryLedger(StandardTestDispatcher(testScheduler)).handle
        val base = makeLedgerQueryLoader(
            makeOrderRepository(handle),
            makeCampaignRepository(handle),
            makeLookupRepository(handle, NameCollator { lhs, rhs -> lhs.compareTo(rhs) }),
        )
        var isFailing = true
        val loader = object : LedgerQueryLoader {
            override suspend fun loadOrders() = if (isFailing) failure else base.loadOrders()
            override suspend fun loadCampaigns() = if (isFailing) failure else base.loadCampaigns()
            override suspend fun loadLookups() = if (isFailing) failure else base.loadLookups()
            override suspend fun loadReminderLinks() = if (isFailing) failure else base.loadReminderLinks()
        }
        val queries = makeLedgerQueries(handle.changes, backgroundScope, loader)
        val sources = listOf(queries.orders, queries.campaigns, queries.lookups, queries.reminderLinks)
        val results = sources.map { mutableListOf<Boolean>() }
        sources.zip(results).forEach { (source, received) ->
            backgroundScope.launch { source.results.collect { received += it.content is PersistenceResult.Success } }
        }
        runCurrent()
        isFailing = false

        // When
        queries.reloadAfterFailures()
        runCurrent()

        // Then
        assertEquals(List(4) { listOf(false, true) }, results.map { it.toList() })
    }

    /**
     * 訂閱一次並取得第一個結果的內容
     *
     * @param T 查詢讀到的內容型別
     * @return 讀到的內容；讀取失敗時測試失敗
     */
    private suspend fun <T : Any> LedgerQuerySource<T>.firstContent(): T = results.first().content.valueOrFail()

    /**
     * 第一次讀主檔時付款方式失敗，並計算讀取次數
     *
     * @property base 實際的讀取方式
     */
    private class PartialLookupLoader(private val base: LedgerQueryLoader) : LedgerQueryLoader by base {

        /** 讀過訂單的次數 */
        var orderLoadCount = 0
            private set

        /** 讀過主檔的次數 */
        var lookupLoadCount = 0
            private set

        /**
         * 讀取全部訂單
         *
         * @return 實際讀到的結果
         */
        override suspend fun loadOrders(): PersistenceResult<List<LedgerOrder>> {
            orderLoadCount += 1
            return base.loadOrders()
        }

        /**
         * 讀取全部主檔
         *
         * @return 第一次是付款方式讀取失敗的結果，之後是實際讀到的結果
         */
        override suspend fun loadLookups(): PersistenceResult<LookupCatalogReadResult> {
            lookupLoadCount += 1
            if (lookupLoadCount > 1) return base.loadLookups()
            val failures = mapOf(LookupCatalogKind.PAYMENT_METHOD to PersistenceFailure.DatabaseUnavailable)
            return PersistenceResult.Success(LookupCatalogReadResult(LookupCatalog(), failures))
        }
    }
}
