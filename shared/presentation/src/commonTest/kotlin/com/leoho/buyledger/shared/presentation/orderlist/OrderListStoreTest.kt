@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.orderlist

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.capabilities.AiSummaryProviderOption
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEvent
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventBus
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.OrderUpdateOutcome
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.SeenOrder
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.FakeLedgerQuerySource
import com.leoho.buyledger.shared.presentation.HeldDispatcher
import com.leoho.buyledger.shared.presentation.RecordingFaultReporter
import com.leoho.buyledger.shared.presentation.ResidentTabActivity
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.StoreTester
import com.leoho.buyledger.shared.presentation.finishHeldComputations
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.settings.FakePreferenceStorage
import com.leoho.buyledger.shared.presentation.statistics.AdjustableCalendarSource
import com.leoho.buyledger.shared.presentation.statistics.AdjustableClock
import com.leoho.buyledger.shared.presentation.statistics.ControlledEnvironmentEvents
import com.leoho.buyledger.shared.presentation.statistics.StatisticsLedger
import com.leoho.buyledger.shared.presentation.statistics.publishLedger
import com.leoho.buyledger.shared.presentation.statistics.publishOrderFailure
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import com.leoho.buyledger.shared.presentation.testStore
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試訂單清單的 Store：讀取、重試、寫入、刪除、AI 摘要與關閉 */
class OrderListStoreTest {

    /** 由測試送出結果的訂單查詢 */
    private val orderSource = FakeLedgerQuerySource<List<LedgerOrder>>()

    /** 由測試送出結果的開團查詢 */
    private val campaignSource = FakeLedgerQuerySource<List<Campaign>>()

    /** 由測試送出結果的主檔查詢 */
    private val lookupSource = FakeLedgerQuerySource<LookupCatalogReadResult>()

    /** 訂單寫入替身 */
    private val edits = FakeOrderListEdits()

    /** 偏好儲存替身 */
    private val preferenceStorage = FakePreferenceStorage()

    /** 環境事件替身 */
    private val environment = ControlledEnvironmentEvents()

    /** 可調整的時鐘 */
    private val clock = AdjustableClock(listNow)

    /** 可調整的曆法來源 */
    private val calendarSource = AdjustableCalendarSource()

    /** 最近一次 [loadOrders] 整理好的內容 */
    private var currentData: OrderListData? = null

    /** 驗證訂單、開團與日期脈絡到齊後顯示列，只訂閱帳本、主檔與環境事件 */
    @Test
    fun send_開始後資料到齊_顯示內容() = testList {
        // Given / When
        val data = loadOrders(listOf(makeListOrder("A")))

        // Then
        assertEquals(listOf("A"), data.rows.map { it.id })
        assertEquals(1, orderSource.subscriberCount)
        assertEquals(1, campaignSource.subscriberCount)
        assertEquals(1, lookupSource.subscriberCount)
    }

    /** 驗證第一次讀取失敗時顯示失敗，重試回到載入中並重新讀取訂單與開團 */
    @Test
    fun send_第一次讀取失敗後重試_重新讀取() = testList {
        // Given
        send(Started)
        receiveDateContext(makeListMoment())
        publishOrderFailure(orderSource, campaignSource)
        receive(LedgerLoadFailed) { failingLedger() }
        expectFault(StoreFaultKind.LOAD_FAILED)

        // When
        send(OrderListIntent.RetryRequested) {
            copy(loadState = OrderListLoadState.LOADING, inputs = inputs.copy(isLedgerReloadNeeded = false))
        }
        receive(DateContextRead(makeListMoment()))

        // Then
        assertEquals(1, orderSource.reloadCount)
        assertEquals(1, campaignSource.reloadCount)
        assertEquals(0, lookupSource.reloadCount)
    }

    // spectra-scenario: campaign-analytics-surfaces / Opening the orders tab after a failed first load requests the orders again
    /** 驗證啟動時第一次讀取失敗，打開訂單分頁就重新讀取並列出訂單，不需要其他畫面重試 */
    @Test
    fun send_第一次讀取失敗後畫面出現_重新讀取並列出訂單() = testList {
        // Given
        send(Started)
        val moment = makeListMoment()
        receiveDateContext(moment)
        publishOrderFailure(orderSource, campaignSource)
        receive(LedgerLoadFailed) { failingLedger() }
        expectFault(StoreFaultKind.LOAD_FAILED)

        // When
        send(OrderListIntent.ScreenAppeared) {
            copy(loadState = OrderListLoadState.LOADING, inputs = inputs.copy(isLedgerReloadNeeded = false))
        }
        receive(DateContextRead(moment))
        val orders = listOf(makeListOrder("A"))
        publishLedger(orderSource, campaignSource, orders)
        val ledger = StatisticsLedger(orders, emptyList())
        receive(LedgerReceived(ledger, isCampaignReadFailed = false)) { copy(inputs = inputs.copy(ledger = ledger)) }
        val data = makeOrderListData(orders, emptyList(), OrderListCatalog(), moment, null, listCollator)
        var listed: OrderListState? = null
        receive(DataDerived(data)) { receivingData(data).state.also { listed = it } }

        // Then
        assertEquals(1, orderSource.reloadCount)
        assertEquals(1, campaignSource.reloadCount)
        assertEquals(listOf("A"), listed?.listedIds())
        assertEquals(OrderListLoadState.LOADED, listed?.loadState)
    }

    /** 驗證已經顯示內容後讀取失敗保留內容，下次畫面出現時重新讀取 */
    @Test
    fun results_顯示中讀取失敗_保留內容並在出現時重讀() = testList {
        // Given
        val data = loadOrders(listOf(makeListOrder("A")))

        // When
        publishOrderFailure(orderSource, campaignSource)
        receive(LedgerLoadFailed) { failingLedger() }
        expectFault(StoreFaultKind.LOAD_FAILED)
        send(OrderListIntent.ScreenAppeared) { copy(inputs = inputs.copy(isLedgerReloadNeeded = false)) }
        receive(DateContextRead(makeListMoment())) { this }
        receive(DataDerived(data))

        // Then
        assertEquals(1, orderSource.reloadCount)
        assertEquals(1, campaignSource.reloadCount)
    }

    // spectra-scenario: lookup-management / One kind fails to read
    /** 驗證類別與付款方式主檔讀取失敗時保留原本的內容，畫面出現時重新讀取主檔 */
    @Test
    fun results_類別主檔讀取失敗_保留類別並重讀() = testList {
        // Given
        val orders = listOf(makeListOrder("A"))
        val first = loadOrders(orders)
        val catalog = OrderListCatalog(categories = listOf("書籍"), paymentMethodNames = listOf("信用卡"))
        val method = PaymentMethodInfo("信用卡", PaymentMethodFlags(isCardless = false, isBankTransfer = false))
        val lookups = LookupCatalog(categories = listOf("書籍"), paymentMethods = listOf(method))
        lookupSource.succeed(LookupCatalogReadResult(lookups, emptyMap()))
        receive(LookupsReceived(LookupCatalogReadResult(lookups, emptyMap()))) {
            copy(inputs = inputs.copy(catalog = catalog))
        }
        val data = makeOrderListData(orders, emptyList(), catalog, makeListMoment(), first, listCollator)
        receive(DataDerived(data)) { receivingData(data).state }

        // When
        val kinds = listOf(LookupCatalogKind.CATEGORY, LookupCatalogKind.PAYMENT_METHOD)
        val failures = kinds.associateWith { PersistenceFailure.DatabaseUnavailable }
        val failed = LookupCatalogReadResult(LookupCatalog(), failures)
        lookupSource.succeed(failed)
        receive(LookupsReceived(failed)) { copy(inputs = inputs.copy(isLookupReloadNeeded = true)) }
        repeat(kinds.size) { expectFault(StoreFaultKind.LOAD_FAILED) }
        send(OrderListIntent.ScreenAppeared) { copy(inputs = inputs.copy(isLookupReloadNeeded = false)) }
        receive(DateContextRead(makeListMoment()))
        receive(DataDerived(data))

        // Then
        assertEquals(listOf("書籍"), data.options.availableCategories)
        assertEquals(listOf("信用卡"), data.options.availablePaymentMethods)
        assertEquals(1, lookupSource.reloadCount)
        assertEquals(0, orderSource.reloadCount)
    }

    // spectra-scenario: shared-presentation-store / An order changes while another tab is on screen
    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /** 驗證分頁不在畫面上時保留原本的列；回到畫面才以最新的訂單與時間整理一次，並通知多排除的訂單 */
    @Test
    fun results_分頁不在畫面上時訂單與日期改變_回到畫面才整理一次() = testList {
        // Given
        val first = loadOrders(listOf(makeListOrder("A")))
        send(OrderListIntent.DatePeriodPicked(OrderListDatePeriod.THIS_MONTH)) {
            copy(datePeriod = OrderListDatePeriod.THIS_MONTH).refiltered()
        }
        expectOutputs(OrderListOutput.FiltersChanged)
        send(OrderListIntent.TabVisibilityChanged(isVisible = false)) {
            copy(inputs = inputs.copy(tab = ResidentTabActivity(isVisible = false)))
        }

        // When
        val june = taipeiTime("2026-06-01T09:00:00")
        val orders = listOf(makeListOrder("B").copy(date = june), makeListOrder("A"))
        val ledger = StatisticsLedger(orders, emptyList())
        publishLedger(orderSource, campaignSource, orders)
        receive(LedgerReceived(ledger, isCampaignReadFailed = false)) {
            val tab = ResidentTabActivity(isVisible = false, isCalculationDeferred = true)
            copy(inputs = inputs.copy(ledger = ledger, tab = tab))
        }
        clock.instant = june
        environment.send(AppEnvironmentEvent.FOREGROUND)
        receive(EnvironmentChanged)
        val moment = makeListMoment(june)
        receive(DateContextRead(moment)) { copy(inputs = inputs.copy(moment = moment)) }
        testScope.testScheduler.runCurrent()

        // Then
        send(OrderListIntent.TabVisibilityChanged(isVisible = true)) {
            assertEquals(listOf("A"), listedIds())
            copy(inputs = inputs.copy(tab = ResidentTabActivity(isCatchingUp = true)))
        }
        receive(DateContextRead(moment))
        val data = makeOrderListData(orders, emptyList(), OrderListCatalog(), moment, first, listCollator)
        receive(DataDerived(data)) {
            val updated = receivingData(data).state
            assertEquals(listOf("B"), updated.listedIds())
            assertEquals(ResidentTabActivity(), updated.inputs.tab)
            updated
        }
        expectOutputs(OrderListOutput.DatePeriodExcluded(listOf("A")))
    }

    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /** 驗證離開期間跨月而且沒有環境事件時，回到畫面先讀日期脈絡，以現在的時間整理 */
    @Test
    fun send_離開期間跨月而且沒有環境事件_以現在的時間整理() = testList {
        // Given
        val first = loadOrders(listOf(makeListOrder("A")))
        send(OrderListIntent.DatePeriodPicked(OrderListDatePeriod.THIS_MONTH)) {
            copy(datePeriod = OrderListDatePeriod.THIS_MONTH).refiltered()
        }
        expectOutputs(OrderListOutput.FiltersChanged)
        send(OrderListIntent.TabVisibilityChanged(isVisible = false)) {
            copy(inputs = inputs.copy(tab = ResidentTabActivity(isVisible = false)))
        }
        val june = taipeiTime("2026-06-01T09:00:00")
        clock.instant = june
        val orders = listOf(makeListOrder("B").copy(date = june), makeListOrder("A"))
        val ledger = StatisticsLedger(orders, emptyList())
        publishLedger(orderSource, campaignSource, orders)
        receive(LedgerReceived(ledger, isCampaignReadFailed = false)) {
            val tab = ResidentTabActivity(isVisible = false, isCalculationDeferred = true)
            copy(inputs = inputs.copy(ledger = ledger, tab = tab))
        }

        // When
        send(OrderListIntent.TabVisibilityChanged(isVisible = true)) {
            copy(inputs = inputs.copy(tab = ResidentTabActivity(isCatchingUp = true)))
        }
        val moment = makeListMoment(june)
        receive(DateContextRead(moment)) { copy(inputs = inputs.copy(moment = moment)) }

        // Then
        val data = makeOrderListData(orders, emptyList(), OrderListCatalog(), moment, first, listCollator)
        receive(DataDerived(data)) {
            val updated = receivingData(data).state
            assertEquals(listOf("B"), updated.listedIds())
            updated
        }
        expectOutputs(OrderListOutput.DatePeriodExcluded(listOf("A")))
    }

    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /** 驗證補算時讀不到日期脈絡時以上一次的脈絡整理，新的訂單不會漏掉 */
    @Test
    fun results_補算時讀不到日期脈絡_以上一次的脈絡整理() = testList {
        // Given
        val first = loadOrders(listOf(makeListOrder("A")))
        send(OrderListIntent.TabVisibilityChanged(isVisible = false)) {
            copy(inputs = inputs.copy(tab = ResidentTabActivity(isVisible = false)))
        }
        val orders = listOf(makeListOrder("B"), makeListOrder("A"))
        val ledger = StatisticsLedger(orders, emptyList())
        publishLedger(orderSource, campaignSource, orders)
        receive(LedgerReceived(ledger, isCampaignReadFailed = false)) {
            val tab = ResidentTabActivity(isVisible = false, isCalculationDeferred = true)
            copy(inputs = inputs.copy(ledger = ledger, tab = tab))
        }
        calendarSource.failure = IllegalStateException()

        // When
        send(OrderListIntent.TabVisibilityChanged(isVisible = true)) {
            copy(inputs = inputs.copy(tab = ResidentTabActivity(isCatchingUp = true)))
        }

        // Then
        expectFault(StoreFaultKind.EFFECT_FAILED)
        receive(DateContextUnavailable)
        val data = makeOrderListData(orders, emptyList(), OrderListCatalog(), makeListMoment(), first, listCollator)
        receive(DataDerived(data)) {
            val updated = receivingData(data).state
            assertEquals(listOf("B", "A"), updated.listedIds())
            updated
        }
    }

    // spectra-scenario: shared-presentation-store / The orders of a customer are opened after a change
    /** 驗證分頁不在畫面上時指定客戶，等回到畫面整理好才通知一次 */
    @Test
    fun results_分頁不在畫面上時指定客戶_整理好才通知一次() = testList {
        // Given
        val first = loadOrders(listOf(makeListOrder("A")))
        send(OrderListIntent.TabVisibilityChanged(isVisible = false)) {
            copy(inputs = inputs.copy(tab = ResidentTabActivity(isVisible = false)))
        }
        val orders = listOf(makeListOrder("B", customerName = "Bob"), makeListOrder("A"))
        val ledger = StatisticsLedger(orders, emptyList())
        publishLedger(orderSource, campaignSource, orders)
        receive(LedgerReceived(ledger, isCampaignReadFailed = false)) {
            val tab = ResidentTabActivity(isVisible = false, isCalculationDeferred = true)
            copy(inputs = inputs.copy(ledger = ledger, tab = tab))
        }

        // When
        send(OrderListIntent.CustomerOrdersRequested("Bob")) {
            val changed = copy(searchText = "Bob", inputs = inputs.copy(isFilterResultPending = true)).refiltered()
            assertTrue(changed.isFilterResultPending)
            changed
        }
        receive(DateContextRead(makeListMoment()))
        send(OrderListIntent.TabVisibilityChanged(isVisible = true)) {
            copy(inputs = inputs.copy(tab = ResidentTabActivity(isCatchingUp = true)))
        }
        receive(DateContextRead(makeListMoment()))
        val data = makeOrderListData(orders, emptyList(), OrderListCatalog(), makeListMoment(), first, listCollator)
        receive(DataDerived(data)) {
            val updated = receivingData(data).state
            assertEquals(listOf("B"), updated.listedIds())
            assertFalse(updated.isFilterResultPending)
            updated
        }

        // Then
        expectOutputs(OrderListOutput.FiltersChanged)
    }

    // spectra-scenario: shared-presentation-store / The orders of a customer are opened after a change
    /** 驗證由其他分頁開啟客戶的訂單時，依序回到畫面、指定客戶與畫面出現，只整理並通知一次 */
    @Test
    fun send_回到畫面後立刻指定客戶_只整理並通知一次() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = false))
        publishLedger(orderSource, campaignSource, listOf(makeListOrder("A"), makeListOrder("B", customerName = "Bob")))
        testScheduler.runCurrent()

        // When
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = true))
        store.send(OrderListIntent.CustomerOrdersRequested("Bob"))
        store.send(OrderListIntent.ScreenAppeared)
        testScheduler.runCurrent()

        // Then
        assertEquals(1, computeDispatcher.heldCount)
        assertTrue(store.state.value.isFilterResultPending)
        assertEquals(emptyList(), store.takeOutputs())

        // When
        finishHeldComputations(computeDispatcher)

        // Then
        assertEquals(0, computeDispatcher.heldCount)
        assertEquals(listOf("B"), store.state.value.listedIds())
        assertEquals(listOf(OrderListOutput.FiltersChanged), store.takeOutputs())
        store.close()
        testScheduler.runCurrent()
    }

    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /** 驗證補算還沒完成時畫面出現不重新啟動整理，完成之後畫面出現照常重新整理 */
    @Test
    fun send_補算中畫面出現_完成前不重新啟動計算() = runTest {
        // 不用 `StoreTester`：要讓整理停在完成之前
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = false))
        publishOrders("A", "B")
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // When
        store.send(OrderListIntent.ScreenAppeared)
        testScheduler.runCurrent()

        // Then
        assertEquals(1, computeDispatcher.heldCount)

        // When
        finishHeldComputations(computeDispatcher)
        store.send(OrderListIntent.ScreenAppeared)
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf("A", "B"), store.state.value.listedIds())
        assertEquals(1, computeDispatcher.heldCount)
        store.close()
        testScheduler.runCurrent()
    }

    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /** 驗證離開期間讀取失敗時，補算還沒完成也會在畫面出現時重新讀取，但不重新啟動整理 */
    @Test
    fun send_讀取失敗而且補算中畫面出現_重新讀取但不重新啟動計算() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = false))
        publishOrders("A", "B")
        publishOrderFailure(orderSource, campaignSource)
        testScheduler.runCurrent()
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // When
        store.send(OrderListIntent.ScreenAppeared)
        testScheduler.runCurrent()

        // Then
        assertEquals(1, orderSource.reloadCount)
        assertEquals(1, computeDispatcher.heldCount)
        store.close()
        testScheduler.runCurrent()
    }

    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /** 驗證畫面出現早於分頁回到畫面時只啟動一次整理 */
    @Test
    fun send_畫面出現早於分頁回到畫面_只計算一次() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = false))
        publishOrders("A", "B")

        // When
        store.send(OrderListIntent.ScreenAppeared)
        testScheduler.runCurrent()
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // Then
        assertEquals(1, computeDispatcher.heldCount)
        finishHeldComputations(computeDispatcher)
        assertEquals(listOf("A", "B"), store.state.value.listedIds())
        store.close()
        testScheduler.runCurrent()
    }

    /** 驗證補算還沒完成時使用者要求重試，重新啟動整理 */
    @Test
    fun send_補算中要求重試_重新啟動計算() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = false))
        publishOrders("A", "B")
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // When
        store.send(OrderListIntent.RetryRequested)
        testScheduler.runCurrent()

        // Then
        assertEquals(2, computeDispatcher.heldCount)
        finishHeldComputations(computeDispatcher)
        assertEquals(listOf("A", "B"), store.state.value.listedIds())
        store.close()
        testScheduler.runCurrent()
    }

    // spectra-scenario: shared-presentation-store / The tab returns without a change
    /** 驗證整理進行中離開畫面而且沒有新內容時整理完並顯示，回到畫面不再整理 */
    @Test
    fun results_計算中離開畫面且沒有新內容_算完並顯示() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        publishOrders("A", "B")
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = false))

        // When
        finishHeldComputations(computeDispatcher)
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf("A", "B"), store.state.value.listedIds())
        assertEquals(0, computeDispatcher.heldCount)
        store.close()
        testScheduler.runCurrent()
    }

    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /** 驗證整理進行中離開畫面後收到新訂單時取消過時的整理，回到畫面以最新的訂單補算 */
    @Test
    fun results_計算中離開畫面後收到新內容_取消計算並於回到畫面時補算() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        publishOrders("A", "B")
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = false))

        // When
        publishOrders("A", "B", "C")
        finishHeldComputations(computeDispatcher)

        // Then
        assertEquals(listOf("A"), store.state.value.listedIds())

        // When
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()
        finishHeldComputations(computeDispatcher)

        // Then
        assertEquals(listOf("A", "B", "C"), store.state.value.listedIds())
        store.close()
        testScheduler.runCurrent()
    }

    // spectra-scenario: shared-presentation-store / The tab returns without a change
    /** 驗證補算還在讀日期脈絡時離開畫面而且沒有新內容，讀到後仍整理 */
    @Test
    fun results_補算讀取日期脈絡時離開畫面_讀到後仍整理() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = false))
        publishOrders("A", "B")

        // When
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = true))
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = false))
        testScheduler.runCurrent()
        finishHeldComputations(computeDispatcher)

        // Then
        assertEquals(listOf("A", "B"), store.state.value.listedIds())
        store.close()
        testScheduler.runCurrent()
    }

    /** 驗證補算中離開畫面後回到前景時取消補算，回到畫面才整理 */
    @Test
    fun results_補算中離開畫面後回到前景_取消補算並於回到畫面時整理() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = false))
        publishOrders("A", "B")
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = false))

        // When
        environment.send(AppEnvironmentEvent.FOREGROUND)
        testScheduler.runCurrent()
        finishHeldComputations(computeDispatcher)

        // Then
        assertEquals(listOf("A"), store.state.value.listedIds())

        // When
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()
        finishHeldComputations(computeDispatcher)

        // Then
        assertEquals(listOf("A", "B"), store.state.value.listedIds())
        store.close()
        testScheduler.runCurrent()
    }

    /** 驗證補算失敗後保留原本的列，下次畫面出現照常重新整理 */
    @Test
    fun results_補算失敗_下次畫面出現照常計算() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val reporter = RecordingFaultReporter()
        val store = openHeldStore(computeDispatcher, reporter)
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = false))
        val unreadableOrder = makeListOrder("B").copy(chargedAmount = BigDecimal.parseString("1" + "0".repeat(38)))
        publishLedger(orderSource, campaignSource, listOf(unreadableOrder))
        testScheduler.runCurrent()
        store.send(OrderListIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()
        finishHeldComputations(computeDispatcher)

        // When
        store.send(OrderListIntent.ScreenAppeared)
        testScheduler.runCurrent()

        // Then
        assertEquals(1, computeDispatcher.heldCount)
        assertEquals(listOf("A"), store.state.value.listedIds())
        assertEquals(listOf(StoreFaultKind.EFFECT_FAILED), reporter.faults.map { it.kind })
        store.close()
        testScheduler.runCurrent()
    }

    // spectra-scenario: shared-presentation-store / The first content is computed off screen
    /** 驗證分頁不在畫面上而且還沒有清單時照常整理，沒有變更時回到畫面不再整理 */
    @Test
    fun results_分頁不在畫面上而且還沒有清單_照常整理() = testList {
        // Given
        send(Started)
        val moment = makeListMoment()
        receiveDateContext(moment)
        send(OrderListIntent.TabVisibilityChanged(isVisible = false)) {
            copy(inputs = inputs.copy(tab = ResidentTabActivity(isVisible = false)))
        }

        // When
        val orders = listOf(makeListOrder("A"))
        val ledger = StatisticsLedger(orders, emptyList())
        publishLedger(orderSource, campaignSource, orders)
        receive(LedgerReceived(ledger, isCampaignReadFailed = false)) { copy(inputs = inputs.copy(ledger = ledger)) }
        val data = makeOrderListData(orders, emptyList(), OrderListCatalog(), moment, null, listCollator)
        receive(DataDerived(data)) { receivingData(data).state }

        // Then
        send(OrderListIntent.TabVisibilityChanged(isVisible = true)) {
            copy(inputs = inputs.copy(tab = ResidentTabActivity()))
        }
        testScope.testScheduler.runCurrent()
    }

    // spectra-scenario: navigation-path-integrity / Date context refresh clears an order excluded by a date filter
    /** 驗證篩選沿用記錄的時間，跨月後回到前景才更新，多排除的訂單通知父層 */
    @Test
    fun events_跨月回到前景_送出排除的訂單() = testList {
        // Given
        val orders = listOf(makeListOrder("A"))
        val first = loadOrders(orders)
        clock.instant = taipeiTime("2026-06-01T09:00:00")
        send(OrderListIntent.DatePeriodPicked(OrderListDatePeriod.THIS_MONTH)) {
            val filtered = copy(datePeriod = OrderListDatePeriod.THIS_MONTH).refiltered()
            assertEquals(listOf("A"), filtered.rows.map { it.id })
            filtered
        }
        expectOutputs(OrderListOutput.FiltersChanged)

        // When
        environment.send(AppEnvironmentEvent.FOREGROUND)
        receive(EnvironmentChanged)
        val moment = makeListMoment(clock.instant)
        receive(DateContextRead(moment)) { copy(inputs = inputs.copy(moment = moment)) }
        val data = makeOrderListData(orders, emptyList(), OrderListCatalog(), moment, first, listCollator)
        receive(DataDerived(data)) { receivingData(data).state }

        // Then
        expectOutputs(OrderListOutput.DatePeriodExcluded(listOf("A")))
    }

    // spectra-scenario: navigation-path-integrity / Date context refresh clears an order excluded by a date filter / current order after a date context refresh
    // spectra-scenario: navigation-path-integrity / The list updates its date context when it appears
    /** 驗證跨月後清單再次出現時更新日期脈絡，只通知這次才被排除的訂單，更新前就被狀態排除的不通知 */
    @Test
    fun send_跨月後清單出現_只通知這次排除的訂單() = testList {
        // Given
        clock.instant = taipeiTime("2026-04-30T12:00:00")
        val april = makeListMoment(clock.instant)
        val date = taipeiTime("2026-04-24T10:00:00")
        val current = makeListOrder("BL-2604-017", date = date)
        val changedElsewhere = makeListOrder("BL-2604-018", date = date)
        val first = loadOrders(listOf(current, changedElsewhere), moment = april)
        send(OrderListIntent.DatePeriodPicked(OrderListDatePeriod.THIS_MONTH)) {
            copy(datePeriod = OrderListDatePeriod.THIS_MONTH).refiltered()
        }
        expectOutputs(OrderListOutput.FiltersChanged)
        send(OrderListIntent.StatusFilterPicked(OrderStatus.CONFIRMED)) {
            val filtered = copy(statusFilter = OrderStatus.CONFIRMED).refiltered()
            assertEquals(listOf("BL-2604-017", "BL-2604-018"), filtered.listedIds())
            filtered
        }
        expectOutputs(OrderListOutput.FiltersChanged)
        val orders = listOf(current, changedElsewhere.copy(status = OrderStatus.ARRIVED))
        publishLedger(orderSource, campaignSource, orders)
        val ledger = StatisticsLedger(orders, emptyList())
        receive(LedgerReceived(ledger, isCampaignReadFailed = false)) { copy(inputs = inputs.copy(ledger = ledger)) }
        val changed = makeOrderListData(orders, emptyList(), OrderListCatalog(), april, first, listCollator)
        receive(DataDerived(changed)) {
            val updated = receivingData(changed).state
            assertEquals(listOf("BL-2604-017"), updated.listedIds())
            updated
        }
        clock.instant = taipeiTime("2026-05-01T09:00:00")

        // When
        send(OrderListIntent.ScreenAppeared)
        val may = makeListMoment(clock.instant)
        receive(DateContextRead(may)) { copy(inputs = inputs.copy(moment = may)) }
        val data = makeOrderListData(orders, emptyList(), OrderListCatalog(), may, changed, listCollator)
        receive(DataDerived(data)) {
            val updated = receivingData(data).state
            assertEquals(emptyList(), updated.listedIds())
            updated
        }

        // Then
        expectOutputs(OrderListOutput.DatePeriodExcluded(listOf("BL-2604-017")))
    }

    /** 驗證改狀態時帶畫面看到的狀態寫入，成功後放行，清單內容等訂閱更新 */
    @Test
    fun send_改狀態成功_寫入一次並放行() = testList {
        // Given
        val order = makeListOrder("A")
        edits.store(order)
        loadOrders(listOf(order))

        // When
        send(OrderListIntent.StatusChangeRequested("A", OrderStatus.ARRIVED)) { pending("A") }
        receive(StatusWriteFinished(listOf("A"), null, emptyList())) { released() }

        // Then
        assertEquals(
            listOf(listOf<Any>("updateStatus", listOf(SeenOrder("A", OrderStatus.CONFIRMED)), OrderStatus.ARRIVED)),
            edits.calls,
        )
    }

    /** 驗證畫面上已經是已合併的訂單可以改回一般狀態，寫入帶已合併 */
    @Test
    fun send_已合併訂單改回一般狀態_帶已合併寫入() = testList {
        // Given
        val order = makeListOrder("A", status = OrderStatus.MERGED)
        edits.store(order)
        loadOrders(listOf(order))

        // When
        send(OrderListIntent.StatusChangeRequested("A", OrderStatus.CONFIRMED)) { pending("A") }
        receive(StatusWriteFinished(listOf("A"), null, emptyList())) { released() }

        // Then
        assertEquals(
            listOf(listOf<Any>("updateStatus", listOf(SeenOrder("A", OrderStatus.MERGED)), OrderStatus.CONFIRMED)),
            edits.calls,
        )
    }

    /** 驗證訂單已在別處合併時不寫入，顯示衝突通知 */
    @Test
    fun send_改狀態衝突_顯示已在別處變更() = testList {
        // Given
        val merged = makeListOrder("A", status = OrderStatus.MERGED)
        edits.updateResult = PersistenceResult.Success(OrderUpdateOutcome.Conflict(listOf(merged)))
        loadOrders(listOf(makeListOrder("A")))

        // When
        send(OrderListIntent.StatusChangeRequested("A", OrderStatus.ARRIVED)) { pending("A") }

        // Then
        receive(StatusWriteFinished(listOf("A"), OrderListNotice.CHANGED_ELSEWHERE, emptyList())) {
            released().copy(notice = OrderListNotice.CHANGED_ELSEWHERE)
        }
    }

    /** 驗證要改的訂單已經不存在時顯示已不存在，並通知父層移除 */
    @Test
    fun send_改狀態時訂單已刪除_顯示已不存在() = testList {
        // Given
        loadOrders(listOf(makeListOrder("A")))

        // When
        send(OrderListIntent.StatusChangeRequested("A", OrderStatus.ARRIVED)) { pending("A") }

        // Then
        receive(StatusWriteFinished(listOf("A"), OrderListNotice.NO_LONGER_EXISTS, listOf("A"))) {
            released().copy(notice = OrderListNotice.NO_LONGER_EXISTS)
        }
        expectOutputs(OrderListOutput.OrderRemoved("A"))
    }

    // spectra-scenario: order-write-ordering / Failed single status change leaves the order untouched
    /** 驗證資料庫寫入失敗時保留列並顯示改狀態失敗，可以再試一次 */
    @Test
    fun send_改狀態寫入失敗_顯示失敗並可重試() = testList {
        // Given
        edits.updateResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        loadOrders(listOf(makeListOrder("A")))
        send(OrderListIntent.StatusChangeRequested("A", OrderStatus.ARRIVED)) { pending("A") }
        receive(StatusWriteFinished(listOf("A"), OrderListNotice.STATUS_UPDATE_FAILED, emptyList())) {
            released().copy(notice = OrderListNotice.STATUS_UPDATE_FAILED)
        }

        // When
        edits.updateResult = null
        edits.store(makeListOrder("A"))
        send(OrderListIntent.NoticeDismissed) { copy(notice = null) }
        send(OrderListIntent.StatusChangeRequested("A", OrderStatus.ARRIVED)) { pending("A") }
        receive(StatusWriteFinished(listOf("A"), null, emptyList())) { released() }

        // Then
        assertEquals(2, edits.calls.size)
    }

    /** 驗證通知還沒關閉時又有操作失敗，改成告知最新的失敗 */
    @Test
    fun send_通知還開著又失敗_改成最新的通知() = testList {
        // Given
        edits.updateResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        loadOrders(listOf(makeListOrder("A")))
        send(OrderListIntent.StatusChangeRequested("A", OrderStatus.MERGED)) {
            copy(notice = OrderListNotice.MERGED_STATUS_REJECTED)
        }

        // When
        send(OrderListIntent.StatusChangeRequested("A", OrderStatus.ARRIVED)) { pending("A") }

        // Then
        receive(StatusWriteFinished(listOf("A"), OrderListNotice.STATUS_UPDATE_FAILED, emptyList())) {
            released().copy(notice = OrderListNotice.STATUS_UPDATE_FAILED)
        }
    }

    /** 驗證寫入途中再送一次同一筆不會寫第二次 */
    @Test
    fun send_寫入途中重複改狀態_只寫一次() = testList {
        // Given
        val gate = CompletableDeferred<Unit>()
        val order = makeListOrder("A")
        edits.store(order)
        edits.beforeReturn = { gate.await() }
        loadOrders(listOf(order))
        send(OrderListIntent.StatusChangeRequested("A", OrderStatus.ARRIVED)) { pending("A") }
        testScope.testScheduler.runCurrent()

        // When
        send(OrderListIntent.StatusChangeRequested("A", OrderStatus.DELIVERED))
        gate.complete(Unit)
        receive(StatusWriteFinished(listOf("A"), null, emptyList())) { released() }

        // Then
        assertEquals(1, edits.calls.size)
    }

    /** 驗證狀態相同或訂單不存在時不寫入 */
    @Test
    fun send_狀態相同或訂單不存在_不寫入() = testList {
        // Given
        loadOrders(listOf(makeListOrder("A")))

        // When
        send(OrderListIntent.StatusChangeRequested("A", OrderStatus.CONFIRMED))
        send(OrderListIntent.StatusChangeRequested("missing", OrderStatus.ARRIVED))

        // Then
        assertEquals(emptyList(), edits.calls)
    }

    /** 驗證批次改狀態只寫狀態不同的勾選訂單，立刻離開多選模式 */
    @Test
    fun send_批次改狀態_只寫狀態不同的訂單() = testList {
        // Given
        val orders = listOf(
            makeListOrder("A"),
            makeListOrder("B", status = OrderStatus.ARRIVED),
            makeListOrder("C"),
        )
        edits.store(*orders.toTypedArray())
        loadOrders(orders)
        send(OrderListIntent.SelectionModeToggled) { copy(isSelecting = true) }
        send(OrderListIntent.SelectAllTapped) { selecting(setOf("A", "B", "C")) }

        // When
        send(OrderListIntent.BatchStatusPicked(OrderStatus.ARRIVED)) {
            copy(isSelecting = false).selecting(emptySet())
        }
        receive(StatusWriteFinished(emptyList(), null, emptyList()))

        // Then
        assertEquals(
            listOf(
                listOf<Any>(
                    "updateStatus",
                    listOf(SeenOrder("A", OrderStatus.CONFIRMED), SeenOrder("C", OrderStatus.CONFIRMED)),
                    OrderStatus.ARRIVED,
                ),
            ),
            edits.calls,
        )
    }

    /** 驗證批次中部分訂單已不存在時通知父層移除 */
    @Test
    fun send_批次部分訂單已刪除_送出移除的訂單() = testList {
        // Given
        val orders = listOf(makeListOrder("A"), makeListOrder("B"))
        edits.store(orders.first())
        loadOrders(orders)
        send(OrderListIntent.SelectAllTapped) { selecting(setOf("A", "B")) }

        // When
        send(OrderListIntent.BatchStatusPicked(OrderStatus.ARRIVED)) { selecting(emptySet()) }
        receive(StatusWriteFinished(emptyList(), null, listOf("B")))

        // Then
        expectOutputs(OrderListOutput.OrderRemoved("B"))
    }

    // spectra-scenario: order-batch-status-update / A selected order was merged in the meantime
    /** 驗證批次中有訂單已在別處合併時顯示已在別處變更，還在的訂單不當成移除 */
    @Test
    fun send_批次中有訂單已合併_顯示已在別處變更() = testList {
        // Given
        val merged = makeListOrder("A", status = OrderStatus.MERGED)
        edits.updateResult = PersistenceResult.Success(
            OrderUpdateOutcome.Conflict(listOf(merged, makeListOrder("B"))),
        )
        loadOrders(listOf(makeListOrder("A"), makeListOrder("B")))
        send(OrderListIntent.SelectAllTapped) { selecting(setOf("A", "B")) }

        // When
        send(OrderListIntent.BatchStatusPicked(OrderStatus.ARRIVED)) { selecting(emptySet()) }

        // Then
        receive(StatusWriteFinished(emptyList(), OrderListNotice.CHANGED_ELSEWHERE, emptyList())) {
            copy(notice = OrderListNotice.CHANGED_ELSEWHERE)
        }
    }

    // spectra-scenario: order-batch-status-update / Failed batch changes nothing
    /** 驗證批次寫入失敗時顯示批次失敗通知，多選模式仍然離開 */
    @Test
    fun send_批次寫入失敗_顯示批次失敗() = testList {
        // Given
        edits.updateResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        loadOrders(listOf(makeListOrder("A")))
        send(OrderListIntent.SelectionModeToggled) { copy(isSelecting = true) }
        send(OrderListIntent.OrderSelectionToggled("A")) { selecting(setOf("A")) }

        // When
        send(OrderListIntent.BatchStatusPicked(OrderStatus.ARRIVED)) {
            copy(isSelecting = false).selecting(emptySet())
        }

        // Then
        receive(StatusWriteFinished(emptyList(), OrderListNotice.BATCH_STATUS_UPDATE_FAILED, emptyList())) {
            copy(notice = OrderListNotice.BATCH_STATUS_UPDATE_FAILED)
        }
    }

    /** 驗證批次選已合併或沒有要改的訂單時不寫入 */
    @Test
    fun send_批次沒有要改的訂單_不寫入() = testList {
        // Given
        loadOrders(listOf(makeListOrder("A", status = OrderStatus.ARRIVED)))
        send(OrderListIntent.SelectionModeToggled) { copy(isSelecting = true) }
        send(OrderListIntent.OrderSelectionToggled("A")) { selecting(setOf("A")) }

        // When
        send(OrderListIntent.BatchStatusPicked(OrderStatus.MERGED))
        send(OrderListIntent.BatchStatusPicked(OrderStatus.ARRIVED)) {
            copy(isSelecting = false).selecting(emptySet())
        }

        // Then
        assertEquals(emptyList(), edits.calls)
    }

    /** 驗證多選模式的勾選、全選、清除與離開，篩選掉的勾選保留 */
    @Test
    fun send_多選操作_維持勾選與全選判斷() = testList {
        // Given
        loadOrders(listOf(makeListOrder("A"), makeListOrder("B", customerName = "Bob")))
        send(OrderListIntent.SelectionModeToggled) { copy(isSelecting = true) }
        send(OrderListIntent.OrderSelectionToggled("A")) { selecting(setOf("A")) }
        send(OrderListIntent.SearchTextChanged("bob")) {
            val searched = copy(searchText = "bob").refiltered()
            assertEquals(setOf("A"), searched.selectedOrderIds)
            assertEquals(false, searched.isAllSelected)
            searched
        }
        expectOutputs(OrderListOutput.FiltersChanged)

        // When / Then
        send(OrderListIntent.OrderSelectionToggled("B")) {
            val both = selecting(setOf("A", "B"))
            assertEquals(true, both.isAllSelected)
            both
        }
        send(OrderListIntent.SelectAllTapped) { selecting(setOf("B")) }
        send(OrderListIntent.OrderSelectionToggled("B")) { selecting(emptySet()) }
        send(OrderListIntent.OrderSelectionToggled("B")) { selecting(setOf("B")) }
        send(OrderListIntent.SelectionCleared) {
            val cleared = selecting(emptySet())
            assertEquals(true, cleared.isSelecting)
            cleared
        }
        send(OrderListIntent.OrderSelectionToggled("B")) { selecting(setOf("B")) }
        send(OrderListIntent.SelectionModeToggled) { copy(isSelecting = false).selecting(emptySet()) }
    }

    /** 驗證沒有列出任何訂單時全選不算全部勾選 */
    @Test
    fun send_沒有訂單時全選_不是全部勾選() = testList {
        // Given
        loadOrders(emptyList())

        // When / Then
        send(OrderListIntent.SelectAllTapped) {
            val selected = selecting(emptySet())
            assertEquals(false, selected.isAllSelected)
            selected
        }
    }

    // spectra-scenario: destructive-action-safeguard / Successful deletion removes the item
    /** 驗證刪除先詢問，確認後寫入一次並通知父層 */
    @Test
    fun send_確認刪除_刪除一次並通知() = testList {
        // Given
        val order = makeListOrder("A", customerName = "Bob")
        edits.store(order)
        loadOrders(listOf(order))
        send(OrderListIntent.DeleteOrderTapped("A")) {
            copy(deleteConfirmation = OrderListDeleteConfirmation("A", "Bob"))
        }
        send(OrderListIntent.DeleteOrderTapped("A"))

        // When
        send(OrderListIntent.DeleteConfirmed) { deletionPending("A") }
        send(OrderListIntent.DeleteConfirmed)
        send(OrderListIntent.DeleteOrderTapped("A"))
        receive(OrderDeleted("A")) { deletionReleased() }

        // Then
        expectOutputs(OrderListOutput.OrderRemoved("A"))
        assertEquals(listOf(listOf<Any>("removeOrder", "A")), edits.calls)
    }

    /** 驗證刪除的回覆晚於資料庫更新時，訂單已經不在清單上仍通知父層 */
    @Test
    fun send_刪除的回覆晚於更新_仍通知訂單移除() = testList {
        // Given
        val gate = CompletableDeferred<Unit>()
        edits.beforeReturn = { gate.await() }
        val order = makeListOrder("A", customerName = "Bob")
        edits.store(order)
        val first = loadOrders(listOf(order))
        send(OrderListIntent.DeleteOrderTapped("A")) {
            copy(deleteConfirmation = OrderListDeleteConfirmation("A", "Bob"))
        }
        send(OrderListIntent.DeleteConfirmed) { deletionPending("A") }

        // When
        publishLedger(orderSource, campaignSource, emptyList())
        val ledger = StatisticsLedger(emptyList(), emptyList())
        receive(LedgerReceived(ledger, isCampaignReadFailed = false)) { copy(inputs = inputs.copy(ledger = ledger)) }
        val moment = makeListMoment()
        val data = makeOrderListData(emptyList(), emptyList(), OrderListCatalog(), moment, first, listCollator)
        receive(DataDerived(data)) { receivingData(data).state }
        gate.complete(Unit)

        // Then
        receive(OrderDeleted("A")) { deletionReleased() }
        expectOutputs(OrderListOutput.OrderRemoved("A"))
    }

    /** 驗證取消刪除與不存在的訂單不會刪除 */
    @Test
    fun send_取消刪除或訂單不存在_不寫入() = testList {
        // Given
        loadOrders(listOf(makeListOrder("A")))

        // When
        send(OrderListIntent.DeleteOrderTapped("missing"))
        send(OrderListIntent.DeleteOrderTapped("A")) {
            copy(deleteConfirmation = OrderListDeleteConfirmation("A", "Amy"))
        }
        send(OrderListIntent.DeleteDismissed) { copy(deleteConfirmation = null) }

        // Then
        assertEquals(emptyList(), edits.calls)
    }

    /** 驗證刪除失敗時保留訂單、顯示刪除失敗，不通知父層移除 */
    @Test
    fun send_刪除失敗_顯示刪除失敗() = testList {
        // Given
        edits.removeResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        loadOrders(listOf(makeListOrder("A")))
        send(OrderListIntent.DeleteOrderTapped("A")) {
            copy(deleteConfirmation = OrderListDeleteConfirmation("A", "Amy"))
        }

        // When
        send(OrderListIntent.DeleteConfirmed) { deletionPending("A") }

        // Then
        receive(OrderDeleteFailed("A")) { deletionReleased().copy(notice = OrderListNotice.DELETE_FAILED) }
    }

    /** 驗證新增、編輯與合併的意圖送出開啟畫面的輸出，不能合併的訂單沒有作用 */
    @Test
    fun send_開啟表單與合併_送出目的地() = testList {
        // Given
        loadOrders(listOf(makeListOrder("A"), makeListOrder("M", status = OrderStatus.MERGED)))

        // When
        send(OrderListIntent.NewOrderTapped)

        // Then
        expectOutputs(OrderListOutput.Navigate(Destination.OrderForm(OrderEditSeed.New(campaignName = null))))

        // When
        send(OrderListIntent.EditOrderTapped("missing"))
        send(OrderListIntent.EditOrderTapped("A"))

        // Then
        expectOutputs(OrderListOutput.Navigate(Destination.OrderForm(OrderEditSeed.Existing("A"))))

        // When
        send(OrderListIntent.MergeOrderTapped("M"))
        send(OrderListIntent.MergeOrderTapped("A"))

        // Then
        expectOutputs(OrderListOutput.Navigate(Destination.OrderMerge("A")))
    }

    /**
     * 驗證 AI 摘要啟用時以目前列出的訂單組提示；沒有選過模型時送出跟隨預設
     *
     * @return 測試的結果
     */
    @Test
    fun send_摘要已啟用_送出提示(): TestResult {
        preferenceStorage.values[PreferencesCodec.AI_SUMMARY_ENABLED_KEY] = true
        val orders = listOf(
            makeListOrder("A", items = listOf(makeListItem("口紅")), categories = listOf("美妝")),
            makeListOrder("B", items = listOf(makeListItem("書"))),
        )
        return testList {
            // Given
            loadOrders(orders)
            send(OrderListIntent.CategoryOrdersRequested("美妝")) {
                copy(selectedCategories = setOf("美妝")).refiltered()
            }
            expectOutputs(OrderListOutput.FiltersChanged)
            receive(DateContextRead(makeListMoment()))
            receive(DataDerived(requireNotNull(currentData)))

            // When
            send(OrderListIntent.AiSummaryTapped)
            val provider = AiSummaryProviderOption.defaultOption
            val prompt = summaryPrompt(orders.take(1), setOf("美妝"), listCollator)
            receive(AiSummaryPrepared(prompt, provider.id, chosenModel = null))

            // Then
            expectOutputs(OrderListOutput.AiSummaryRequested(prompt, provider.id, chosenModel = null))
        }
    }

    /**
     * 驗證 AI 摘要使用設定選的模型
     *
     * @return 測試的結果
     */
    @Test
    fun send_選了其他模型_摘要使用該模型(): TestResult {
        val provider = AiSummaryProviderOption.defaultOption
        val model = "claude-haiku-5-5"
        preferenceStorage.values[PreferencesCodec.AI_SUMMARY_ENABLED_KEY] = true
        preferenceStorage.values[PreferencesCodec.AI_SUMMARY_PROVIDER_KEY] = provider.id
        preferenceStorage.values[PreferencesCodec.AI_SUMMARY_MODEL_KEY] = model
        val orders = listOf(makeListOrder("A", items = listOf(makeListItem("口紅"))))
        return testList {
            // Given
            loadOrders(orders)

            // When
            send(OrderListIntent.AiSummaryTapped)

            // Then
            val prompt = summaryPrompt(orders, emptySet(), listCollator)
            receive(AiSummaryPrepared(prompt, provider.id, model))
            expectOutputs(OrderListOutput.AiSummaryRequested(prompt, provider.id, model))
        }
    }

    // spectra-scenario: shared-presentation-store / Opening the settings from the order list
    /** 驗證 AI 摘要沒啟用時只提示，前往設定送出設定頁的目的地 */
    @Test
    fun send_摘要未啟用_提示並可前往設定() = testList {
        // Given
        loadOrders(listOf(makeListOrder("A")))
        send(OrderListIntent.AiSummaryTapped)
        receive(AiSummaryUnavailable) { copy(isAiSummaryDisabledAlertShown = true) }

        // When
        send(OrderListIntent.AiSettingsTapped) { copy(isAiSummaryDisabledAlertShown = false) }

        // Then
        expectOutputs(OrderListOutput.Navigate(Destination.Settings))
    }

    /** 驗證送出刪除後同一輪關閉，寫入仍然執行一次 */
    @Test
    fun close_送出後同一輪關閉_仍寫入一次() = runTest {
        // Given
        val store = openLoadedStore(makeTestRuntime(), listOf(makeListOrder("A")))
        store.send(OrderListIntent.DeleteOrderTapped("A"))

        // When
        store.send(OrderListIntent.DeleteConfirmed)
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf(listOf<Any>("removeOrder", "A")), edits.calls)
    }

    /** 驗證關閉後才失敗的寫入記錄下來並計數一次 */
    @Test
    fun close_關閉後寫入失敗_計數加一() = runTest {
        // Given
        val reporter = RecordingFaultReporter()
        val runtime = makeTestRuntime(reporter)
        val gate = CompletableDeferred<Unit>()
        edits.removeResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        edits.beforeReturn = { gate.await() }
        val store = openLoadedStore(runtime, listOf(makeListOrder("A")))
        store.send(OrderListIntent.DeleteOrderTapped("A"))
        store.send(OrderListIntent.DeleteConfirmed)
        testScheduler.runCurrent()

        // When
        store.close()
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(1L, runtime.lateFailureCount.value)
        assertEquals(listOf(StoreFaultKind.LATE_COMMIT_FAILED), reporter.faults.map { it.kind })
    }

    /**
     * 以窮舉的方式測試訂單清單的 reducer
     *
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testList(
        body: suspend StoreTester<OrderListState, OrderListIntent, OrderListOutput>.() -> Unit,
    ): TestResult = testStore(
        makeReducer = {
            OrderListReducer(
                orders = orderSource,
                campaigns = campaignSource,
                lookups = lookupSource,
                edits = edits,
                preferences = PreferencesRepository(preferenceStorage, backgroundScope),
                environmentEvents = AppEnvironmentEventBus(environment, backgroundScope),
                clock = clock,
                calendarSource = calendarSource,
                nameCollator = listCollator,
            )
        },
        runningEffects = setOf<EffectKey>(
            OrderListEffectKey.OBSERVE_LEDGER,
            OrderListEffectKey.OBSERVE_LOOKUPS,
            OrderListEffectKey.OBSERVE_ENVIRONMENT,
        ),
        body = body,
    )

    /**
     * 以建立 Store 的函式建立並讀入訂單
     *
     * @param runtime 執行環境
     * @param orders 查詢讀到的訂單
     * @return 已經顯示內容的 Store
     */
    private fun TestScope.openLoadedStore(
        runtime: StoreRuntime,
        orders: List<LedgerOrder>,
    ): Store<OrderListState, OrderListIntent, OrderListOutput> {
        val store = makeOrderListStore(
            runtime = runtime,
            orders = orderSource,
            campaigns = campaignSource,
            lookups = lookupSource,
            edits = edits,
            preferences = PreferencesRepository(preferenceStorage, backgroundScope),
            environmentEvents = AppEnvironmentEventBus(environment, backgroundScope),
            clock = clock,
            calendarSource = calendarSource,
            nameCollator = listCollator,
        )
        testScheduler.runCurrent()
        publishLedger(orderSource, campaignSource, orders)
        testScheduler.runCurrent()
        return store
    }

    /**
     * 建立已經顯示只有訂單 A 的 Store，之後的整理停在完成之前
     *
     * @param computeDispatcher 暫停整理的派送器
     * @param reporter 記錄錯誤的物件
     * @return 所在分頁在畫面上的 Store
     */
    private fun TestScope.openHeldStore(
        computeDispatcher: HeldDispatcher,
        reporter: RecordingFaultReporter = RecordingFaultReporter(),
    ): Store<OrderListState, OrderListIntent, OrderListOutput> {
        val runtime = makeTestRuntime(reporter, computeDispatcher = computeDispatcher)
        val store = openLoadedStore(runtime, listOf(makeListOrder("A")))
        finishHeldComputations(computeDispatcher)
        return store
    }

    /**
     * 帳本改成指定編號的訂單，並處理到整理啟動
     *
     * @param ids 訂單編號，依帳本的順序
     */
    private fun TestScope.publishOrders(vararg ids: String) {
        publishLedger(orderSource, campaignSource, ids.map { makeListOrder(it) })
        testScheduler.runCurrent()
    }

    /**
     * 開始讀取並讀入訂單與開團，說明到內容顯示為止
     *
     * @param orders 查詢讀到的訂單
     * @param campaigns 查詢讀到的開團
     * @param moment 預期讀到的時間與曆法，要和時鐘目前的時間一致
     * @return 整理好的內容
     */
    private fun StoreTester<OrderListState, OrderListIntent, OrderListOutput>.loadOrders(
        orders: List<LedgerOrder>,
        campaigns: List<Campaign> = emptyList(),
        moment: OrderListMoment = makeListMoment(),
    ): OrderListData {
        send(Started)
        receiveDateContext(moment)
        publishLedger(orderSource, campaignSource, orders, campaigns)
        val ledger = StatisticsLedger(orders, campaigns)
        receive(LedgerReceived(ledger, isCampaignReadFailed = false)) { copy(inputs = inputs.copy(ledger = ledger)) }
        val data = makeOrderListData(orders, campaigns, OrderListCatalog(), moment, null, listCollator)
        receive(DataDerived(data)) { receivingData(data).state }
        currentData = data
        return data
    }

    /**
     * 說明第一次讀到的時間與曆法
     *
     * @param moment 預期讀到的內容
     */
    private fun StoreTester<OrderListState, OrderListIntent, OrderListOutput>.receiveDateContext(
        moment: OrderListMoment,
    ) {
        receive(DateContextRead(moment)) { copy(inputs = inputs.copy(moment = moment)) }
    }

    /**
     * 單筆改狀態寫入中的狀態
     *
     * @param orderId 訂單編號
     * @return 加上寫入中訂單的狀態
     */
    private fun OrderListState.pending(orderId: String): OrderListState =
        copy(inputs = inputs.copy(pendingStatusIds = setOf(orderId)))

    /**
     * 單筆改狀態寫入結束的狀態
     *
     * @return 沒有寫入中訂單的狀態
     */
    private fun OrderListState.released(): OrderListState = copy(inputs = inputs.copy(pendingStatusIds = emptySet()))

    /**
     * 刪除寫入中的狀態
     *
     * @param orderId 訂單編號
     * @return 關閉確認並記下寫入中訂單的狀態
     */
    private fun OrderListState.deletionPending(orderId: String): OrderListState =
        copy(deleteConfirmation = null, inputs = inputs.copy(pendingDeleteIds = setOf(orderId)))

    /**
     * 刪除寫入結束的狀態
     *
     * @return 沒有寫入中訂單的狀態
     */
    private fun OrderListState.deletionReleased(): OrderListState =
        copy(inputs = inputs.copy(pendingDeleteIds = emptySet()))
}
