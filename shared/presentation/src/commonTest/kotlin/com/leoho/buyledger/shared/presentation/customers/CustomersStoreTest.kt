@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.customers

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.HeldDispatcher
import com.leoho.buyledger.shared.presentation.MockLedgerQuerySource
import com.leoho.buyledger.shared.presentation.RecordingFaultReporter
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.StoreTester
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.testStore
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant

/** 測試客戶頁的 Store：讀取、彙總、失敗、重試與輸出 */
class CustomersStoreTest {

    /** 依 UTF-16 的順序比較，讓結果不受平台的名稱排序影響 */
    private val collator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) }

    /** 由測試送出結果的訂單查詢；每個測試各有一個 */
    private val source = MockLedgerQuerySource<List<LedgerOrder>>()

    /** 驗證開始讀取後、查詢還沒有結果時是載入中，而且訂閱還在 */
    @Test
    fun send_開始讀取後還沒有結果_顯示載入中() = testCustomers {
        // Given / When
        send(Started) { copy(content = CustomersContent.Loading) }
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(1, source.subscriberCount)
    }

    // spectra-scenario: honest-state-feedback / Customers screen failure is not shown as an empty result
    /** 驗證第一次讀取就失敗時顯示讀取失敗，不是空清單 */
    @Test
    fun results_第一次讀取失敗_顯示讀取失敗() = testCustomers {
        // Given
        send(Started)

        // When
        source.fail()

        // Then
        receive(CustomersLoadFailed) { copy(content = CustomersContent.Failed) }
        expectFault(StoreFaultKind.LOAD_FAILED)
    }

    // spectra-scenario: customer-summary / Empty state when there are no orders
    /** 驗證讀到的訂單是空的時顯示空清單 */
    @Test
    fun results_沒有訂單_顯示空清單() = testCustomers {
        // Given
        send(Started)

        // When / Then
        receiveOrders(orders = emptyList(), expected = emptyList())
    }

    // spectra-scenario: customer-summary / Aggregate orders by customer
    /** 驗證每位客戶一列，帶有筆數、累計消費與最近訂單日期，依累計消費由高到低排列 */
    @Test
    fun results_三位客戶的訂單_彙總並依累計消費排列() = testCustomers {
        // Given
        val orders = listOf(
            makeOrder(id = "1", customerName = "Amy", chargedAmount = "300", day = 1),
            makeOrder(id = "2", customerName = "Amy", chargedAmount = "200", day = 5),
            makeOrder(id = "3", customerName = "Bob", chargedAmount = "400", day = 2),
            makeOrder(id = "4", customerName = "Cara", chargedAmount = "100", day = 3),
        )
        send(Started)

        // When / Then
        receiveOrders(
            orders,
            expected = listOf(
                makeItem(name = "Amy", orderCount = 2, totalSpent = "500", day = 5),
                makeItem(name = "Bob", orderCount = 1, totalSpent = "400", day = 2),
                makeItem(name = "Cara", orderCount = 1, totalSpent = "100", day = 3),
            ),
        )
    }

    // spectra-scenario: customer-summary / Customers with equal total spent are ordered by name
    /** 驗證累計消費相同的客戶依名稱排列，訂單的順序改變後結果相同 */
    @Test
    fun results_累計消費相同_依名稱排列() = testCustomers {
        // Given
        val orders = listOf(
            makeOrder(id = "1", customerName = "Bob", chargedAmount = "300"),
            makeOrder(id = "2", customerName = "Amy", chargedAmount = "300"),
            makeOrder(id = "3", customerName = "Cara", chargedAmount = "500"),
        )
        val expected = listOf(
            makeItem(name = "Cara", orderCount = 1, totalSpent = "500"),
            makeItem(name = "Amy", orderCount = 1, totalSpent = "300"),
            makeItem(name = "Bob", orderCount = 1, totalSpent = "300"),
        )
        send(Started)

        // When / Then
        receiveOrders(orders, expected)
        receiveOrders(orders.reversed(), expected)
    }

    /** 驗證客戶多於名額時，強調區塊依清單的順序取前三位 */
    @Test
    fun topCustomers_多於三位客戶_依清單的順序取前三位() {
        // Given
        val names = listOf("Dora", "Amy", "Cara", "Bob")
        val customers = names.map { makeItem(name = it, orderCount = 1, totalSpent = "300") }

        // When
        val content = CustomersContent.Loaded(customers)

        // Then
        assertEquals(names.take(3), content.topCustomers.map { it.name })
        assertEquals(3, content.topCustomerLimit)
    }

    /** 驗證客戶不到名額時，強調區塊列出全部客戶，名額不變 */
    @Test
    fun topCustomers_不到三位客戶_全部列出而且名額不變() {
        // Given
        val customers = listOf("Bob", "Amy").map { makeItem(name = it, orderCount = 1, totalSpent = "300") }

        // When
        val content = CustomersContent.Loaded(customers)

        // Then
        assertEquals(customers, content.topCustomers)
        assertEquals(3, content.topCustomerLimit)
    }

    // spectra-scenario: customer-summary / Orders change while the screen is open
    /** 驗證顯示中收到變更後的訂單時直接換成新的彙總，中間不回到載入中 */
    @Test
    fun results_顯示中訂單改變_直接換成新的彙總() = testCustomers {
        // Given
        val orders = listOf(
            makeOrder(id = "1", customerName = "Amy", chargedAmount = "500"),
            makeOrder(id = "2", customerName = "Bob", chargedAmount = "400"),
        )
        send(Started)
        receiveOrders(
            orders,
            expected = listOf(
                makeItem(name = "Amy", orderCount = 1, totalSpent = "500"),
                makeItem(name = "Bob", orderCount = 1, totalSpent = "400"),
            ),
        )

        // When / Then
        receiveOrders(
            orders + makeOrder(id = "3", customerName = "Bob", chargedAmount = "200"),
            expected = listOf(
                makeItem(name = "Bob", orderCount = 2, totalSpent = "600"),
                makeItem(name = "Amy", orderCount = 1, totalSpent = "500"),
            ),
        )
    }

    // spectra-scenario: customer-summary / A later read fails
    /** 驗證顯示客戶列時重新讀取失敗，保留原本的內容 */
    @Test
    fun results_顯示客戶列時重新讀取失敗_保留客戶列() = testCustomers {
        // Given
        send(Started)
        receiveOrders(
            orders = listOf(makeOrder(id = "1", customerName = "Amy", chargedAmount = "300")),
            expected = listOf(makeItem(name = "Amy", orderCount = 1, totalSpent = "300")),
        )

        // When
        source.fail()

        // Then
        receive(CustomersLoadFailed)
        expectFault(StoreFaultKind.LOAD_FAILED)
    }

    // spectra-scenario: customer-summary / A later read fails
    /** 驗證顯示空清單時重新讀取失敗，保留空清單 */
    @Test
    fun results_顯示空清單時重新讀取失敗_保留空清單() = testCustomers {
        // Given
        send(Started)
        receiveOrders(orders = emptyList(), expected = emptyList())

        // When
        source.fail()

        // Then
        receive(CustomersLoadFailed)
        expectFault(StoreFaultKind.LOAD_FAILED)
    }

    // spectra-scenario: honest-state-feedback / Repeated failure does not loop / state resolution order
    // spectra-scenario: customer-summary / Retrying after a failed load
    // spectra-scenario: honest-state-feedback / Retry restores normal content
    /** 驗證讀取失敗後重試會回到載入中、要求查詢重新讀取，成功後顯示客戶列 */
    @Test
    fun send_讀取失敗後重試_回到載入中再顯示客戶列() = testCustomers {
        // Given
        send(Started)
        source.fail()
        receive(CustomersLoadFailed) { copy(content = CustomersContent.Failed) }
        expectFault(StoreFaultKind.LOAD_FAILED)

        // When
        send(CustomersIntent.RetryRequested) { copy(content = CustomersContent.Loading) }
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(1, source.reloadCount)
        receiveOrders(
            orders = listOf(makeOrder(id = "1", customerName = "Amy", chargedAmount = "300")),
            expected = listOf(makeItem(name = "Amy", orderCount = 1, totalSpent = "300")),
        )
    }

    // spectra-scenario: honest-state-feedback / Repeated failure does not loop
    /** 驗證重試後又失敗時顯示讀取失敗，不自己再讀一次 */
    @Test
    fun send_重試後又失敗_顯示讀取失敗而且不自動重試() = testCustomers {
        // Given
        send(Started)
        source.fail()
        receive(CustomersLoadFailed) { copy(content = CustomersContent.Failed) }
        expectFault(StoreFaultKind.LOAD_FAILED)
        send(CustomersIntent.RetryRequested) { copy(content = CustomersContent.Loading) }

        // When
        source.fail()

        // Then
        receive(CustomersLoadFailed) { copy(content = CustomersContent.Failed) }
        expectFault(StoreFaultKind.LOAD_FAILED)
        testScope.testScheduler.runCurrent()
        assertEquals(1, source.reloadCount)
    }

    /** 驗證按下重試之前已經讀到內容時保留內容，重讀失敗也不蓋掉它 */
    @Test
    fun send_已有內容時重試又失敗_保留內容() = testCustomers {
        // Given
        send(Started)
        receiveOrders(
            orders = listOf(makeOrder(id = "1", customerName = "Amy", chargedAmount = "300")),
            expected = listOf(makeItem(name = "Amy", orderCount = 1, totalSpent = "300")),
        )
        send(CustomersIntent.RetryRequested)
        testScope.testScheduler.runCurrent()

        // When
        source.fail()

        // Then
        receive(CustomersLoadFailed)
        expectFault(StoreFaultKind.LOAD_FAILED)
        assertEquals(1, source.reloadCount)
    }

    // spectra-scenario: shared-presentation-store / Selecting a customer
    /** 驗證點選客戶送出一次前往該客戶訂單的輸出，狀態不變 */
    @Test
    fun send_點選客戶_輸出前往該客戶的訂單() = testCustomers {
        // Given
        send(Started)
        receiveOrders(
            orders = listOf(makeOrder(id = "1", customerName = "Amy", chargedAmount = "300")),
            expected = listOf(makeItem(name = "Amy", orderCount = 1, totalSpent = "300")),
        )

        // When
        send(CustomersIntent.CustomerTapped("Amy"))

        // Then
        expectOutputs(CustomersOutput.Navigate(Destination.OrdersOfCustomer("Amy")))
    }

    /** 驗證讀取失敗的紀錄只有失敗的種類，沒有客戶名稱與金額 */
    @Test
    fun results_讀取失敗_紀錄只有失敗的種類() = testCustomers {
        // Given
        send(Started)

        // When
        source.fail(PersistenceFailure.DataCorruption(entity = "order", identifier = "Amy", field = "300"))
        receive(CustomersLoadFailed) { copy(content = CustomersContent.Failed) }

        // Then
        expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：OBSERVE_ORDERS，DataCorruption")
    }

    // spectra-scenario: shared-presentation-store / A side effect fails unexpectedly
    /** 驗證彙總丟出例外時回報錯誤並顯示讀取失敗，訂閱仍在，重試後照常顯示 */
    @Test
    fun results_彙總丟出例外_回報錯誤而且重試後照常顯示() = testCustomers(nameCollator = makeFailingOnceCollator()) {
        // Given
        val orders = listOf(
            makeOrder(id = "1", customerName = "Amy", chargedAmount = "100"),
            makeOrder(id = "2", customerName = "Bob", chargedAmount = "100"),
        )
        send(Started)

        // When
        source.succeed(orders)
        receive(OrdersReceived(orders))
        expectFault(StoreFaultKind.EFFECT_FAILED)
        receive(CustomersLoadFailed) { copy(content = CustomersContent.Failed) }
        send(CustomersIntent.RetryRequested) { copy(content = CustomersContent.Loading) }

        // Then
        receiveOrders(
            orders,
            expected = listOf(
                makeItem(name = "Amy", orderCount = 1, totalSpent = "100"),
                makeItem(name = "Bob", orderCount = 1, totalSpent = "100"),
            ),
        )
    }

    // spectra-scenario: shared-presentation-store / Restarting a keyed effect
    /** 驗證前一次彙總還沒完成就收到新的訂單時，即使舊的彙總較晚完成，畫面仍是新訂單的結果 */
    @Test
    fun results_舊的彙總較晚完成_畫面是新訂單的結果() = runTest {
        // 不用 `StoreTester`：它的兩個派送器用同一個排程器，無法讓舊的計算排在新的之後完成
        // Given
        val computeDispatcher = HeldDispatcher()
        val runtime = StoreRuntime(
            mainDispatcher = StandardTestDispatcher(testScheduler),
            computeDispatcher = computeDispatcher,
            isMainThread = { true },
            faultReporter = RecordingFaultReporter(),
        )
        val store = makeCustomersStore(runtime, source, collator)
        source.succeed(listOf(makeOrder(id = "1", customerName = "Amy", chargedAmount = "100")))
        testScheduler.runCurrent()
        source.succeed(listOf(makeOrder(id = "2", customerName = "Bob", chargedAmount = "200")))
        testScheduler.runCurrent()
        val heldComputations = computeDispatcher.heldCount

        // When
        computeDispatcher.runNewestFirst()
        testScheduler.runCurrent()

        // Then
        assertEquals(2, heldComputations)
        assertEquals(
            CustomersContent.Loaded(listOf(makeItem(name = "Bob", orderCount = 1, totalSpent = "200"))),
            store.state.value.content,
        )
        store.close()
        testScheduler.runCurrent()
    }

    /** 驗證建立 Store 後不必送意圖就開始讀取，關閉後停止訂閱 */
    @Test
    fun makeCustomersStore_建立後_立刻開始讀取() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式
        // Given
        val reporter = RecordingFaultReporter()

        // When
        val store = makeCustomersStore(makeTestRuntime(reporter), source, collator)
        source.succeed(emptyList())
        testScheduler.runCurrent()
        val subscribersWhileOpen = source.subscriberCount
        val content = store.state.value.content
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1, subscribersWhileOpen)
        assertEquals(CustomersContent.Loaded(emptyList()), content)
        assertEquals(0, source.subscriberCount)
        assertEquals(emptyList(), reporter.faults.toList())
    }

    /**
     * 以窮舉的方式測試客戶頁的 reducer，查詢是 [source]
     *
     * @param nameCollator 客戶名稱的排序規則
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testCustomers(
        nameCollator: NameCollator = collator,
        body: suspend StoreTester<CustomersState, CustomersIntent, CustomersOutput>.() -> Unit,
    ): TestResult = testStore(
        makeReducer = { CustomersReducer(source, nameCollator) },
        runningEffects = setOf<EffectKey>(CustomersEffectKey.OBSERVE_ORDERS),
        body = body,
    )

    /**
     * 由查詢送出訂單，並說明彙總出的客戶列
     *
     * @param orders 查詢讀到的訂單
     * @param expected 預期的客戶列
     */
    private fun StoreTester<CustomersState, CustomersIntent, CustomersOutput>.receiveOrders(
        orders: List<LedgerOrder>,
        expected: List<CustomerItem>,
    ) {
        source.succeed(orders)
        receive(OrdersReceived(orders))
        receive(CustomersLoaded(expected)) { copy(content = CustomersContent.Loaded(expected)) }
    }

    /**
     * 第一次比較時丟出例外的排序規則，之後和 [collator] 相同
     *
     * @return 新的排序規則
     */
    private fun makeFailingOnceCollator(): NameCollator {
        var shouldThrow = true
        return NameCollator { lhs, rhs ->
            if (shouldThrow) {
                shouldThrow = false
                error("比較失敗")
            }
            collator.compare(lhs, rhs)
        }
    }

    /**
     * 測試用的已確認訂單，只指定和客戶頁有關的欄位
     *
     * @param id 訂單編號
     * @param customerName 客戶名稱，縮寫取第一個字
     * @param chargedAmount 向客戶收取的金額
     * @param day 2026 年 3 月的第幾天
     * @return 一般客戶的 [LedgerOrder]
     */
    private fun makeOrder(
        id: String,
        customerName: String,
        chargedAmount: String,
        day: Int = 1,
    ) = LedgerOrder(
        id = id,
        customer = LedgerCustomer(name = customerName, initials = customerName.take(1), tier = CustomerTier.REGULAR),
        status = OrderStatus.CONFIRMED,
        currency = CurrencyCode.TWD,
        date = marchDay(day),
        items = emptyList(),
        itemCost = BigDecimal.ZERO,
        domesticShipping = BigDecimal.ZERO,
        internationalShipping = BigDecimal.ZERO,
        foreignDomesticShipping = BigDecimal.ZERO,
        chargedAmount = BigDecimal.parseString(chargedAmount),
        cardlessDeductionAmount = BigDecimal.ZERO,
        cardlessSupplementAmount = BigDecimal.ZERO,
        orderSource = "",
        categories = emptyList(),
        paymentMethod = "",
        notes = "",
        reconciliationStatus = "",
        campaignNames = emptyList(),
        paymentReceiptStatus = PaymentReceiptStatus.PENDING,
        photos = emptyList(),
        mergedSourceIds = emptyList(),
        feeEntries = emptyList(),
    )

    /**
     * 預期的客戶列，分級是一般客戶
     *
     * @param name 客戶名稱，縮寫取第一個字
     * @param orderCount 計入營收的筆數
     * @param totalSpent 累計消費
     * @param day 最近一筆訂單是 2026 年 3 月的第幾天
     * @return 預期的 [CustomerItem]
     */
    private fun makeItem(
        name: String,
        orderCount: Int,
        totalSpent: String,
        day: Int = 1,
    ) = CustomerItem(
        name = name,
        tier = CustomerTier.REGULAR,
        orderCount = orderCount,
        totalSpent = totalSpent,
        lastOrderEpochMillis = marchDay(day).toEpochMilliseconds(),
    )

    /**
     * 2026 年 3 月某一天的 0 點 (UTC)
     *
     * @param day 1 到 9
     * @return 那一天的時間
     */
    private fun marchDay(day: Int): Instant = Instant.parse("2026-03-0${day}T00:00:00Z")
}
