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

    /** 驗證單筆與多筆儲存都能新增訂單，也能更新已存在的訂單，更新時保留原有的照片 */
    @Test
    fun saveOrder與saveOrders_新訂單與已存在的訂單_都寫得進去() = runTest {
        // Given
        handle.create(temporary.location)

        // When
        val saved = ledger.saveOrder(StagedOrder(rawOrder("A1"), listOf(stage("1", "photo A"))))
        val savedBatch = ledger.saveOrders(
            listOf(
                StagedOrder(rawOrder("A2"), listOf(stage("2", "photo B"))),
                StagedOrder(rawOrder("A1").copy(notes = "new"), emptyList()),
            ),
        )

        // Then
        assertEquals(listOf(LedgerWriteResult.Completed, LedgerWriteResult.Completed), listOf(saved, savedBatch))
        val expected = listOf(rawOrder("A1").copy(notes = "new"), rawOrder("A2"))
        assertEquals(OrdersReadResult.Loaded(expected), ledger.fetchOrders())
        assertEquals(listOf("photo A"), photoContents("A1"))
        assertEquals(listOf("photo B"), photoContents("A2"))
    }

    /** 驗證以新照片取代已存在訂單的照片後，照片改為新的內容，再刪除訂單後訂單清單為空 */
    @Test
    fun saveOrderPersistingPhotos與removeOrder_已存在的訂單_換掉照片後刪除訂單() = runTest {
        // Given
        handle.create(temporary.location)
        ledger.createOrder(StagedOrder(rawOrder("A1"), listOf(stage("1", "photo A"))))

        // When
        val replaced = ledger.saveOrderPersistingPhotos(StagedOrder(rawOrder("A1"), listOf(stage("2", "photo B"))))
        val replacedPhotos = photoContents("A1")
        val removed = ledger.removeOrder("A1")

        // Then
        assertEquals(listOf(LedgerWriteResult.Completed, LedgerWriteResult.Completed), listOf(replaced, removed))
        assertEquals(listOf("photo B"), replacedPhotos)
        assertEquals(OrdersReadResult.Loaded(emptyList()), ledger.fetchOrders())
    }

    /** 驗證合併兩筆訂單時新增合併後的訂單，來源訂單的狀態改為已合併 */
    @Test
    fun mergeOrders_合併兩筆訂單_來源訂單標記為已合併() = runTest {
        // Given
        handle.create(temporary.location)
        ledger.saveOrders(listOf("A1", "A2").map { StagedOrder(rawOrder(it), emptyList()) })

        // When
        val merged = ledger.mergeOrders(StagedOrder(rawOrder("A3"), emptyList()), listOf("A1", "A2"))

        // Then
        assertEquals(OrderCreationResult.Created, merged)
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

        // When
        val results = listOf(
            ledger.fetchOrders(),
            ledger.fetchOrderPhotos("A1"),
            ledger.createOrder(order),
            ledger.saveOrder(order),
            ledger.saveOrders(listOf(order)),
            ledger.saveOrderPersistingPhotos(order),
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
            LedgerWriteResult.Failed(failure),
            LedgerWriteResult.Failed(failure),
            LedgerWriteResult.Failed(failure),
            LedgerWriteResult.Failed(failure),
            OrderCreationResult.Failed(failure),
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

    /** 驗證儲存或合併訂單時只要有一筆金額讀不懂，該次操作都回報資料損毀，不寫入任何訂單，暫存檔也都留在原處 */
    @Test
    fun 儲存與合併訂單_有一筆金額讀不懂_整批都不寫入也不動暫存檔() = runTest {
        // Given
        handle.create(temporary.location)
        val staged = listOf(stage("1", "photo A"), stage("2", "photo B"))
        val valid = StagedOrder(rawOrder("A1"), listOf(staged[0]))
        val invalid = StagedOrder(rawOrder("A2").copy(chargedAmount = "1.2.3"), listOf(staged[1]))

        // When
        val saved = listOf(
            ledger.saveOrders(listOf(valid, invalid)),
            ledger.saveOrder(invalid),
            ledger.saveOrderPersistingPhotos(invalid),
        )
        val merged = ledger.mergeOrders(invalid, emptyList())

        // Then
        val failure =
            LedgerFailure(LedgerFailureKind.DATA_CORRUPTION, "LedgerOrder", "A2", "chargedAmount", "dataCorruption")
        assertEquals(List(3) { LedgerWriteResult.Failed(failure) }, saved)
        assertEquals(OrderCreationResult.Failed(failure), merged)
        assertEquals(OrdersReadResult.Loaded(emptyList()), ledger.fetchOrders())
        assertEquals(staged, staged.filter(::fileExists))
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
