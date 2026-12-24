@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertTrue
import kotlin.time.Clock
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.test.runTest

/** [OrderLedger] 的測試，使用暫存目錄裡的真實資料庫檔案與照片目錄 */
class OrderLedgerTest {

    /** 每個測試各自的暫存目錄，資料庫與照片都在裡面 */
    private val temporary = TemporaryLedger()

    /** 共用資料庫連線的擁有者，使用檔案驅動與系統時鐘 */
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    /** 被測試的訂單讀寫 */
    private val ledger = makeOrderLedger(makeOrderRepository(handle), temporary.location)

    /** 關閉資料庫連線並刪除暫存目錄 */
    @AfterTest
    fun deleteFiles() = runBlocking {
        handle.close()
        temporary.delete()
    }

    /** 驗證含商品、費用與照片的訂單新增後，讀回的欄位與照片順序都相同，暫存檔已搬走，而且照片暫存目錄在照片目錄底下 */
    @Test
    fun createOrder_含商品費用與照片_讀回的內容逐欄位相同() = runTest {
        // Given
        handle.create(temporary.location)
        val staged = listOf(stage("1", "photo B"), stage("2", "photo A!"))

        // When
        val created = ledger.createOrder(StagedOrder(rawOrder("A1"), staged))

        // Then
        assertEquals(OrderCreationResult.Created, created)
        assertEquals(OrdersReadResult.Loaded(listOf(rawOrder("A1"))), ledger.fetchOrders())
        val photos = assertIs<OrderPhotosReadResult.Loaded>(ledger.fetchOrderPhotos("A1")).photos
        assertEquals(listOf("photo B", "photo A!"), photos.map { readFile(it.path).decodeToString() })
        assertEquals(listOf(7L, 8L), photos.map { it.byteCount })
        assertEquals(emptyList(), staged.filter(::fileExists))
        assertEquals("${temporary.location.photosDirectory}/.staging", ledger.photoStagingDirectory)
    }

    /** 驗證新增的編號已存在時回報撞號，原有的訂單不被改寫，新的暫存檔留在原處 */
    @Test
    fun createOrder_編號已存在_回報撞號且暫存檔還在原處() = runTest {
        // Given
        handle.create(temporary.location)
        ledger.createOrder(StagedOrder(rawOrder("A1"), emptyList()))
        val staged = stage("1", "photo A")

        // When
        val result = ledger.createOrder(StagedOrder(rawOrder("A1").copy(notes = "new"), listOf(staged)))

        // Then
        assertEquals(OrderCreationResult.IdentifierCollision("A1"), result)
        assertEquals(OrdersReadResult.Loaded(listOf(rawOrder("A1"))), ledger.fetchOrders())
        assertTrue(fileExists(staged))
    }

    /** 驗證以讀到的內容為基底存檔時寫入新的內容並保留照片，再以舊的內容為基底時收到目前的內容，刪除後沒有內容 */
    @Test
    fun saveOrder_基底是目前過期或已刪除的內容_只有目前的內容寫得進去() = runTest {
        // Given
        handle.create(temporary.location)
        val order = rawOrder("A1")
        val edited = order.copy(notes = "new")
        ledger.createOrder(StagedOrder(order, listOf(stage("1", "photo A"))))

        // When
        val saved = ledger.saveOrder(StagedOrder(edited, emptyList()), base = order)
        val outdated = ledger.saveOrder(StagedOrder(order, emptyList()), base = order)
        val photos = photoContents("A1")
        ledger.removeOrder("A1")
        val removed = ledger.saveOrder(StagedOrder(order, emptyList()), base = order)

        // Then
        val expected =
            listOf(OrderSaveResult.Saved, OrderSaveResult.Conflict(edited), OrderSaveResult.Conflict(current = null))
        assertEquals(expected, listOf(saved, outdated, removed))
        assertEquals(listOf("photo A"), photos)
    }

    // spectra-scenario: shared-ledger-database / Saving an unchanged order from Swift
    /** 驗證 Swift 把日期換算成少 1 毫秒、商品識別碼換了大小寫時仍視為沒有改過，存回後日期與識別碼都和原本相同 */
    @Test
    fun saveOrder_日期差1毫秒而商品識別碼大小寫不同_存回後內容不變() = runTest {
        // Given
        handle.create(temporary.location)
        val lowercased = rawOrder("A1").copy(items = listOf(RawOrderItem("ab-1", "item", 1, "10")))
        val uppercased = rawOrder("A2").copy(items = listOf(RawOrderItem("AB-2", "item", 1, "10")))
        val stored = listOf(lowercased, uppercased)
        stored.forEach { ledger.createOrder(StagedOrder(it, emptyList())) }
        val converted = listOf(
            lowercased.copy(dateEpochMillis = lowercased.dateEpochMillis - 1, items = lowercased.items.withIds("AB-1")),
            uppercased.copy(dateEpochMillis = uppercased.dateEpochMillis - 1, items = uppercased.items.withIds("ab-2")),
        )

        // When
        val results = converted.flatMap { order ->
            val staged = StagedOrder(order, emptyList())
            listOf(ledger.saveOrder(staged, base = order), ledger.saveOrderPersistingPhotos(staged, base = order))
        }

        // Then
        assertEquals(List(4) { OrderSaveResult.Saved }, results)
        assertEquals(OrdersReadResult.Loaded(stored), ledger.fetchOrders())
    }

    /** 驗證日期相差 2 毫秒時三個帶基底的寫入都視為已經改過；使用者改了日期時存成新的日期 */
    @Test
    fun 帶基底的寫入_日期差2毫秒_視為已經改過() = runTest {
        // Given
        handle.create(temporary.location)
        val order = rawOrder("A1")
        ledger.createOrder(StagedOrder(order, emptyList()))
        val outdated = order.copy(dateEpochMillis = order.dateEpochMillis - 2)
        val staged = StagedOrder(outdated, emptyList())

        // When
        val conflicts = listOf(
            ledger.saveOrder(staged, base = outdated),
            ledger.saveOrderPersistingPhotos(staged, base = outdated),
        )
        val merged = ledger.mergeOrders(StagedOrder(rawOrder("M1"), emptyList()), listOf(outdated))
        val moved = ledger.saveOrder(staged, base = order)

        // Then
        assertEquals(List(2) { OrderSaveResult.Conflict(order) }, conflicts)
        assertEquals(OrderMergeResult.SourcesChanged(listOf(order)), merged)
        assertEquals(OrderSaveResult.Saved, moved)
        assertEquals(OrdersReadResult.Loaded(listOf(outdated)), ledger.fetchOrders())
    }

    /** 驗證更新狀態與收款狀態交出更新後的訂單，看到的狀態不是已合併而訂單已經合併時交出目前的內容 */
    @Test
    fun updateStatus與updateReceiptStatus_一般與已合併的訂單_交出更新後或目前的內容() = runTest {
        // Given
        handle.create(temporary.location)
        val order = rawOrder("A1")
        ledger.createOrder(StagedOrder(order, emptyList()))
        val seen = RawSeenOrder("A1", order.status)

        // When
        val shipped = ledger.updateStatus(listOf(seen), "shipping")
        val pending = ledger.updateReceiptStatus(seen, "pending")
        val current = order.copy(status = "shipping", paymentReceiptStatus = "pending")
        ledger.mergeOrders(StagedOrder(rawOrder("M1"), emptyList()), listOf(current))
        val conflicts = listOf(
            ledger.updateStatus(listOf(seen), "arrived"),
            ledger.updateReceiptStatus(seen, "received"),
        )

        // Then
        assertEquals(OrderUpdateResult.Updated(listOf(order.copy(status = "shipping"))), shipped)
        assertEquals(OrderUpdateResult.Updated(listOf(current)), pending)
        assertEquals(List(2) { OrderUpdateResult.Conflict(listOf(current.copy(status = "merged"))) }, conflicts)
    }

    /** 驗證以新照片取代已存在訂單的照片後，照片改為新的內容，再刪除訂單後訂單清單為空 */
    @Test
    fun saveOrderPersistingPhotos與removeOrder_已存在的訂單_換掉照片後刪除訂單() = runTest {
        // Given
        handle.create(temporary.location)
        ledger.createOrder(StagedOrder(rawOrder("A1"), listOf(stage("1", "photo A"))))

        // When
        val staged = StagedOrder(rawOrder("A1"), listOf(stage("2", "photo B")))
        val replaced = ledger.saveOrderPersistingPhotos(staged, base = rawOrder("A1"))
        val replacedPhotos = photoContents("A1")
        val removed = ledger.removeOrder("A1")

        // Then
        assertEquals(OrderSaveResult.Saved, replaced)
        assertEquals(LedgerWriteResult.Completed, removed)
        assertEquals(listOf("photo B"), replacedPhotos)
        assertEquals(OrdersReadResult.Loaded(emptyList()), ledger.fetchOrders())
    }

    /** 驗證合併兩筆訂單時新增合併後的訂單，來源訂單的狀態改為已合併；再次使用同一個編號時回報編號已被使用 */
    @Test
    fun mergeOrders_合併兩筆訂單_來源訂單標記為已合併() = runTest {
        // Given
        handle.create(temporary.location)
        val sources = listOf("A1", "A2").map(::rawOrder)
        sources.forEach { ledger.createOrder(StagedOrder(it, emptyList())) }
        val newOrder = StagedOrder(rawOrder("A3"), emptyList())

        // When
        val merged = ledger.mergeOrders(newOrder, sources)
        val repeated = ledger.mergeOrders(newOrder, sources)

        // Then
        assertEquals(OrderMergeResult.Created, merged)
        assertEquals(OrderMergeResult.IdentifierCollision("A3"), repeated)
        val expected = listOf(
            rawOrder("A1").copy(status = "merged"),
            rawOrder("A2").copy(status = "merged"),
            rawOrder("A3"),
        )
        assertEquals(OrdersReadResult.Loaded(expected), ledger.fetchOrders())
    }

    /** 驗證資料庫關閉後，讀取與各種寫入都回報資料庫無法使用的失敗 */
    @Test
    fun 讀取與寫入_資料庫已關閉_都回報資料庫無法使用() = runTest {
        // Given
        handle.create(temporary.location)
        handle.close()
        val order = StagedOrder(rawOrder("A1"), emptyList())
        val seen = RawSeenOrder("A1", "purchased")

        // When
        val results = listOf(
            ledger.fetchOrders(),
            ledger.fetchOrderPhotos("A1"),
            ledger.createOrder(order),
            ledger.saveOrder(order, base = order.order),
            ledger.saveOrderPersistingPhotos(order, base = order.order),
            ledger.updateStatus(listOf(seen), "shipping"),
            ledger.updateReceiptStatus(seen, "received"),
            ledger.removeOrder("A1"),
            ledger.mergeOrders(order, emptyList()),
        )

        // Then
        val failure =
            LedgerFailure(LedgerFailureKind.DATABASE_UNAVAILABLE, "", "", "", "databaseUnavailable")
        val expected = listOf(
            OrdersReadResult.Failed(failure),
            OrderPhotosReadResult.Failed(failure),
            OrderCreationResult.Failed(failure),
            OrderSaveResult.Failed(failure),
            OrderSaveResult.Failed(failure),
            OrderUpdateResult.Failed(failure),
            OrderUpdateResult.Failed(failure),
            LedgerWriteResult.Failed(failure),
            OrderMergeResult.Failed(failure),
        )
        assertEquals(expected, results)
    }

    /** 驗證訂單的金額讀不懂時，新增回報資料損毀並指出訂單與欄位，不寫入訂單，暫存檔留在原處 */
    @Test
    fun createOrder_金額讀不懂_指出欄位且不寫入也不動暫存檔() = runTest {
        // Given
        handle.create(temporary.location)
        val staged = stage("1", "photo A")

        // When
        val result = ledger.createOrder(StagedOrder(rawOrder("A1").copy(chargedAmount = "1.2.3"), listOf(staged)))

        // Then
        val failure =
            LedgerFailure(LedgerFailureKind.DATA_CORRUPTION, "LedgerOrder", "A1", "chargedAmount", "dataCorruption")
        assertEquals(OrderCreationResult.Failed(failure), result)
        assertEquals(OrdersReadResult.Loaded(emptyList()), ledger.fetchOrders())
        assertTrue(fileExists(staged))
    }

    /** 驗證儲存或合併訂單時，訂單、基底或來源的金額讀不懂都回報資料損毀，不寫入任何訂單，暫存檔也留在原處 */
    @Test
    fun 儲存與合併訂單_訂單基底或來源讀不懂_都不寫入也不動暫存檔() = runTest {
        // Given
        handle.create(temporary.location)
        val order = rawOrder("A1")
        ledger.createOrder(StagedOrder(order, emptyList()))
        val staged = listOf(stage("1", "photo A"))
        val invalid = order.copy(chargedAmount = "1.2.3")
        val pairs = listOf(StagedOrder(invalid, staged) to order, StagedOrder(order, staged) to invalid)

        // When
        val saved = pairs.flatMap { (edited, base) ->
            listOf(ledger.saveOrder(edited, base), ledger.saveOrderPersistingPhotos(edited, base))
        }
        val merged = pairs.map { (newOrder, source) -> ledger.mergeOrders(newOrder, listOf(source)) }

        // Then
        val failure =
            LedgerFailure(LedgerFailureKind.DATA_CORRUPTION, "LedgerOrder", "A1", "chargedAmount", "dataCorruption")
        assertEquals(List(4) { OrderSaveResult.Failed(failure) }, saved)
        assertEquals(List(2) { OrderMergeResult.Failed(failure) }, merged)
        assertEquals(OrdersReadResult.Loaded(listOf(order)), ledger.fetchOrders())
        assertEquals(staged, staged.filter(::fileExists))
    }

    /** 驗證更新狀態時，新的狀態或畫面上的狀態讀不懂都回報資料損毀並指出欄位，改成已合併則回報不能保存，訂單都不變 */
    @Test
    fun 更新狀態_狀態讀不懂或改成已合併_回報失敗且訂單不變() = runTest {
        // Given
        handle.create(temporary.location)
        val order = rawOrder("A1")
        ledger.createOrder(StagedOrder(order, emptyList()))
        val seen = RawSeenOrder("A1", order.status)

        // When
        val results = listOf(
            ledger.updateStatus(listOf(seen), "?"),
            ledger.updateStatus(listOf(seen.copy(status = "?")), "shipping"),
            ledger.updateReceiptStatus(seen, "?"),
            ledger.updateReceiptStatus(seen.copy(status = "?"), "received"),
            ledger.updateStatus(listOf(seen), "merged"),
        )

        // Then
        fun corruption(field: String) =
            LedgerFailure(LedgerFailureKind.DATA_CORRUPTION, "LedgerOrder", "A1", field, "dataCorruption")
        val merged = LedgerFailure(LedgerFailureKind.UNSTORABLE_VALUE, "LedgerOrder", "A1", "status", "unstorableValue")
        val expected = listOf("status", "status", "paymentReceiptStatus", "status").map(::corruption) + merged
        assertEquals(expected.map(OrderUpdateResult::Failed), results)
        assertEquals(OrdersReadResult.Loaded(listOf(order)), ledger.fetchOrders())
    }

    /**
     * 寫入一個照片暫存檔
     *
     * @param name 檔名，接在照片暫存目錄後面
     * @param content 照片的內容，以 UTF-8 編碼寫入
     * @return 暫存檔的路徑
     */
    private fun stage(name: String, content: String): String {
        val path = "${temporary.location.photoStagingDirectory}/$name"
        writeFile(path, content.encodeToByteArray())
        return path
    }

    /**
     * 讀取一筆訂單的照片內容，讀取不是成功時測試失敗
     *
     * @param orderId 訂單編號
     * @return 照片的內容，依顯示的順序
     */
    private suspend fun photoContents(orderId: String): List<String> =
        assertIs<OrderPhotosReadResult.Loaded>(ledger.fetchOrderPhotos(orderId))
            .photos
            .map { readFile(it.path).decodeToString() }

    /**
     * 換掉唯一一項商品的識別碼
     *
     * @param id 新的識別碼
     * @return 其他欄位不變的商品
     */
    private fun List<RawOrderItem>.withIds(id: String): List<RawOrderItem> = map { it.copy(id = id) }

    /**
     * 每個欄位都有值、清單順序都不是字母順序的訂單
     *
     * @param id 訂單編號
     * @return 編號是 `id` 的訂單
     */
    private fun rawOrder(id: String) = RawOrder(
        id = id,
        customerName = "Customer",
        customerInitials = "CU",
        customerTier = "vip",
        status = "purchased",
        currency = "JPY",
        dateEpochMillis = 1_700_000_000_123,
        items = listOf(
            RawOrderItem("I2", "item 2", quantity = 2, unitPrice = "1200"),
            RawOrderItem("I1", "item 1", quantity = 3, unitPrice = "15.5"),
        ),
        itemCost = "801",
        domesticShipping = "60",
        internationalShipping = "120.5",
        foreignDomesticShipping = "30",
        chargedAmount = "1500",
        cardlessDeductionAmount = "40",
        cardlessSupplementAmount = "25",
        orderSource = "source",
        categories = listOf("category 2", "category 1"),
        paymentMethod = "method",
        notes = "notes",
        reconciliationStatus = "reconciled",
        campaignNames = listOf("campaign 2", "campaign 1"),
        paymentReceiptStatus = "received",
        mergedSourceIds = listOf("M2", "M1"),
        feeEntries = listOf(
            RawOrderFeeEntry("fee 2", "rate", "chargedAmount", "roundUp", "0.015", "orderSource"),
            RawOrderFeeEntry("fee 1", "fixedAmount", "foreignCardPayment", "roundDown", "12", "paymentMethod"),
        ),
    )
}
