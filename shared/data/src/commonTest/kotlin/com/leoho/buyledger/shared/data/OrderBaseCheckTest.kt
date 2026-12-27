@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.photo.PhotoInput
import kotlin.test.AfterTest
import kotlin.test.BeforeTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.time.Clock
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext

/** 測試 [OrderRepository] 的寫入和呼叫端看到的內容不同時，不以過期的內容蓋掉訂單 */
class OrderBaseCheckTest {

    /** 測試用的暫存帳本，資料庫與照片都放在它的目錄裡 */
    private val ledger = TemporaryLedger()

    /** 以真實檔案執行的 [DatabaseHandle] */
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    /** 以 [handle] 建立的 [OrderRepository] */
    private val repository = makeOrderRepository(handle)

    /** 建立空的共用資料庫 */
    @BeforeTest
    fun createDatabase() = runBlocking {
        assertEquals(CreateDatabaseResult.Created, handle.create(ledger.location))
    }

    /** 關閉連線並刪除暫存帳本的目錄 */
    @AfterTest
    fun deleteFiles() = runBlocking {
        handle.close()
        ledger.delete()
    }

    // spectra-scenario: persistence-error-contract / A save conflict remains a semantic error
    // spectra-scenario: shared-ledger-database / Saving with an outdated base
    /** 驗證 [RawOrder] 的每個欄位各改一次當作基底時都回報衝突，交出目前的內容，訂單與變更序號都不變 */
    @Test
    fun saveOrder_基底有一個欄位不同_回報衝突且不寫入() = runTest {
        // Given
        val order = create(makeDetailedOrder("A1"))
        val edited = OrderInput(order.copy(notes = "edited"), emptyList())
        val initialSequence = handle.changes.sequence.value

        for ((field, base) in basesWithOneChange(order.toRawOrder())) {
            // When
            val outcome = repository.saveOrder(edited, base.toLedgerOrder().valueOrFail()).valueOrFail()

            // Then
            assertEquals(OrderSaveOutcome.Conflict(order, currentPhotos = emptyList()), outcome, field)
        }
        assertEquals(listOf(order), storedOrders())
        assertEquals(initialSequence, handle.changes.sequence.value)
    }

    /** 驗證 [basesWithOneChange] 涵蓋 [RawOrder] 與它的清單的每個欄位，新增欄位而沒有加進測試時會失敗 */
    @Test
    fun basesWithOneChange_和資料類別的欄位比較_沒有遺漏() {
        // Given
        val order = makeDetailedOrder("A1").toRawOrder()

        // When
        val testedFields = basesWithOneChange(order).map { it.first }

        // Then
        val orderFields = fieldNames(order.copy(items = emptyList(), feeEntries = emptyList())) - "id"
        val itemFields = fieldNames(order.items.first()).map { "items.$it" }
        val feeFields = fieldNames(order.feeEntries.first()).map { "feeEntries.$it" }
        assertEquals((orderFields + itemFields + feeFields).toSet(), testedFields.toSet())
    }

    // spectra-scenario: persistence-error-contract / A save of a deleted order remains a semantic error
    // spectra-scenario: order-write-integrity / Update intent does not insert
    // spectra-scenario: shared-ledger-database / Saving an order that was deleted
    /** 驗證訂單已刪除時兩種存檔都回報沒有目前內容的衝突，不重新新增它，新照片的暫存檔還在，也不通知讀取端 */
    @Test
    fun saveOrder與saveOrderPersistingPhotos_訂單已刪除_回報衝突且不新增() = runTest {
        // Given
        val order = create(makeOrder("A1"), stage("1", "photo A"))
        repository.removeOrder("A1").valueOrFail()
        val initialSequence = handle.changes.sequence.value
        val staged = stage("2", "photo B")
        val edited = OrderInput(order, listOf(staged))

        // When
        val outcomes = listOf(
            repository.saveOrder(edited, order).valueOrFail(),
            repository.saveOrderPersistingPhotos(edited, order, listOf(photoRef("photo A").sha256)).valueOrFail(),
        )

        // Then
        val deleted = OrderSaveOutcome.Conflict(current = null, currentPhotos = emptyList())
        assertEquals(List(2) { deleted }, outcomes)
        assertEquals(emptyList(), storedOrders())
        assertTrue(fileExists(staged.path))
        assertFalse(fileExists(photoPath("photo B")))
        assertEquals(initialSequence, handle.changes.sequence.value)
    }

    // spectra-scenario: shared-ledger-database / A rejected save with a new photo
    /** 驗證帶新照片的存檔因為基底過期而沒有寫入時，原本的照片與新照片的暫存檔都還在 */
    @Test
    fun saveOrderPersistingPhotos_基底過期又帶新照片_原本的照片與暫存檔都還在() = runTest {
        // Given
        val order = create(makeOrder("A1"), stage("1", "photo A"))
        val current = order.copy(notes = "changed elsewhere")
        repository.saveOrder(OrderInput(current, emptyList()), base = order).valueOrFail()
        val staged = stage("2", "photo B")
        val edited = OrderInput(order.copy(notes = "mine"), listOf(staged))

        // When
        val outcomes = listOf(
            repository.saveOrder(edited, base = order).valueOrFail(),
            repository.saveOrderPersistingPhotos(edited, order, listOf(photoRef("photo A").sha256)).valueOrFail(),
        )

        // Then
        assertEquals(List(2) { OrderSaveOutcome.Conflict(current, listOf(photoRef("photo A"))) }, outcomes)
        assertEquals(listOf(current), storedOrders())
        assertEquals(listOf("photo A"), storedPhotos("A1"))
        assertTrue(fileExists(staged.path))
    }

    /** 驗證照片清單和基底完全相同時照常寫入，可以沿用已保存的照片並加上新照片 */
    @Test
    fun saveOrderPersistingPhotos_照片清單和基底相同_換成新的照片() = runTest {
        // Given
        val order = create(makeOrder("A1"), stage("1", "photo A"), stage("2", "photo B"))
        val kept = PhotoInput.Stored(photoRef("photo B").sha256)
        val edited = OrderInput(order, listOf(kept, stage("3", "photo C")))
        val baseHashes = listOf("photo A", "photo B").map { photoRef(it).sha256 }

        // When
        val outcome = repository.saveOrderPersistingPhotos(edited, order, baseHashes).valueOrFail()

        // Then
        assertEquals(OrderSaveOutcome.Saved, outcome)
        assertEquals(listOf("photo B", "photo C"), storedPhotos("A1"))
        assertFalse(fileExists(photoPath("photo A")))
    }

    /** 驗證照片清單比基底少、比基底多或順序不同時回報衝突，資料列、照片檔與暫存檔都不變，也不通知讀取端 */
    @Test
    fun saveOrderPersistingPhotos_照片清單和基底不同_回報衝突且不寫入() = runTest {
        // Given
        val order = create(makeOrder("A1"), stage("1", "photo A"), stage("2", "photo B"))
        val initialSequence = handle.changes.sequence.value
        val staged = stage("3", "photo C")
        val edited = OrderInput(order.copy(notes = "mine"), listOf(staged))
        val outdatedBases = listOf(
            "基底少一張" to listOf("photo A"),
            "基底多一張" to listOf("photo A", "photo B", "photo D"),
            "基底順序不同" to listOf("photo B", "photo A"),
        )
        val current = OrderSaveOutcome.Conflict(order, listOf(photoRef("photo A"), photoRef("photo B")))

        for ((case, contents) in outdatedBases) {
            // When
            val baseHashes = contents.map { photoRef(it).sha256 }
            val outcome = repository.saveOrderPersistingPhotos(edited, order, baseHashes).valueOrFail()

            // Then
            assertEquals(current, outcome, case)
        }
        assertEquals(listOf(order), storedOrders())
        assertEquals(listOf("photo A", "photo B"), storedPhotos("A1"))
        assertTrue(fileExists(staged.path))
        assertFalse(fileExists(photoPath("photo C")))
        assertEquals(initialSequence, handle.changes.sequence.value)
    }

    // spectra-scenario: shared-ledger-database / Only the photos changed elsewhere
    /** 驗證只有照片在別處換過時，以舊的照片雜湊存檔回報衝突並交出目前的照片，目前的照片仍保留 */
    @Test
    fun saveOrderPersistingPhotos_只有照片在別處換過_回報衝突並交出目前的照片() = runTest {
        // Given
        val order = create(makeOrder("A1"), stage("1", "photo A"))
        val baseHashes = listOf(photoRef("photo A").sha256)
        val replaced = OrderInput(order, listOf(stage("2", "photo B")))
        repository.saveOrderPersistingPhotos(replaced, order, baseHashes).valueOrFail()
        val staged = stage("3", "photo C")

        // When
        val outcome = repository
            .saveOrderPersistingPhotos(OrderInput(order, listOf(staged)), order, baseHashes)
            .valueOrFail()

        // Then
        assertEquals(OrderSaveOutcome.Conflict(order, listOf(photoRef("photo B"))), outcome)
        assertEquals(listOf("photo B"), storedPhotos("A1"))
        assertTrue(fileExists(staged.path))
    }

    // spectra-scenario: shared-ledger-database / Saving without touching the photos
    /** 驗證訂單有照片而基底沒有時不算不同，換掉照片後再以同一個基底存檔也不算 */
    @Test
    fun saveOrder_基底不帶照片_不影響比對() = runTest {
        // Given
        val order = create(makeOrder("A1"), stage("1", "photo A"))
        val replaced = OrderInput(order, listOf(stage("2", "photo B")))
        val edited = OrderInput(order.copy(notes = "edited"), emptyList())

        // When
        val outcomes = listOf(
            repository.saveOrderPersistingPhotos(replaced, order, listOf(photoRef("photo A").sha256)).valueOrFail(),
            repository.saveOrder(edited, base = order).valueOrFail(),
        )

        // Then
        assertEquals(List(2) { OrderSaveOutcome.Saved }, outcomes)
        assertEquals(listOf(edited.order), storedOrders())
        assertEquals(listOf("photo B"), storedPhotos("A1"))
    }

    // spectra-scenario: persistence-error-contract / Duplicate order creation remains a semantic error
    // spectra-scenario: order-write-integrity / Concurrent same-identifier writes yield one row
    // spectra-scenario: order-write-integrity / Concurrent same-identifier writes yield one row / Twenty concurrent creates
    /** 驗證二十個新增同時使用相同的編號時，恰好一個成功，其他都回報編號已被使用，而且只有成功的那一筆 */
    @Test
    fun createOrder_二十個新增同時使用相同的編號_只新增一筆() = runTest {
        // Given
        val orders = (1..20).map { makeOrder("order-001").copy(notes = "$it") }

        // When
        val outcomes = inParallel(
            orders.map { order -> { repository.createOrder(OrderInput(order, emptyList())).valueOrFail() } },
        )

        // Then
        assertEquals(1, outcomes.count { it == OrderCreationOutcome.Created })
        assertEquals(19, outcomes.count { it == OrderCreationOutcome.IdentifierCollision("order-001") })
        assertEquals(listOf(orders[outcomes.indexOf(OrderCreationOutcome.Created)]), storedOrders())
    }

    /** 驗證兩個存檔同時以相同的基底送出時，恰好一個成功，另一個收到成功的那一份內容 */
    @Test
    fun saveOrder_兩個存檔同時使用相同的基底_一個成功一個衝突() = runTest {
        // Given
        val order = create(makeOrder("A1"))
        val edits = listOf("first", "second").map { order.copy(notes = it) }

        // When
        val outcomes = inParallel(
            edits.map { edited -> { repository.saveOrder(OrderInput(edited, emptyList()), order).valueOrFail() } },
        )

        // Then
        val stored = storedOrders().single()
        assertEquals(1, outcomes.count { it == OrderSaveOutcome.Saved })
        assertEquals(1, outcomes.count { it == OrderSaveOutcome.Conflict(stored, currentPhotos = emptyList()) })
        assertEquals(edits[outcomes.indexOf(OrderSaveOutcome.Saved)], stored)
    }

    // spectra-scenario: order-batch-status-update / A selected order was deleted in the meantime
    // spectra-scenario: shared-ledger-database / An update after another field changed
    /** 驗證更新狀態只改一個欄位，保留呼叫端沒看到的修改與照片，略過已不存在的編號，並回傳更新後的訂單 */
    @Test
    fun updateStatus_訂單另有修改又有不存在的編號_只改狀態並回傳更新後的訂單() = runTest {
        // Given
        val order = create(makeDetailedOrder("A1"), stage("1", "photo A"))
        val other = create(makeOrder("A2"))
        val current = order.copy(notes = "changed elsewhere")
        repository.saveOrder(OrderInput(current, emptyList()), base = order).valueOrFail()
        val seenOrders = listOf(other, order).map { SeenOrder(it.id, it.status) } +
            SeenOrder("missing", OrderStatus.CONFIRMED)

        // When
        val outcome = repository.updateStatus(seenOrders, OrderStatus.SHIPPING).valueOrFail()

        // Then
        val updated = listOf(other, current).map { it.copy(status = OrderStatus.SHIPPING) }
        assertEquals(OrderUpdateOutcome.Updated(updated), outcome)
        assertEquals(updated.sortedBy { it.id }, storedOrders())
        assertEquals(listOf("photo A"), storedPhotos("A1"))
    }

    // spectra-scenario: shared-ledger-database / Status and receipt status change at the same time
    /** 驗證狀態與收款狀態同時更新時，兩個修改都留下 */
    @Test
    fun updateStatus與updateReceiptStatus_同時更新_兩個修改都留下() = runTest {
        // Given
        val order = create(makeOrder("A1"))
        val seen = SeenOrder("A1", order.status)

        // When
        inParallel(
            listOf(
                { repository.updateStatus(listOf(seen), OrderStatus.SHIPPING).valueOrFail() },
                { repository.updateReceiptStatus(seen, PaymentReceiptStatus.RECEIVED).valueOrFail() },
            ),
        )

        // Then
        val expected =
            order.copy(status = OrderStatus.SHIPPING, paymentReceiptStatus = PaymentReceiptStatus.RECEIVED)
        assertEquals(listOf(expected), storedOrders())
    }

    /** 驗證要更新的訂單全部不存在時，沒有更新任何訂單，變更序號不變 */
    @Test
    fun updateStatus與updateReceiptStatus_訂單都不存在_沒有更新() = runTest {
        // Given
        val seen = SeenOrder("missing", OrderStatus.CONFIRMED)
        val initialSequence = handle.changes.sequence.value

        // When
        val outcomes = listOf(
            repository.updateStatus(listOf(seen), OrderStatus.SHIPPING).valueOrFail(),
            repository.updateReceiptStatus(seen, PaymentReceiptStatus.RECEIVED).valueOrFail(),
        )

        // Then
        assertEquals(List(2) { OrderUpdateOutcome.Updated(emptyList()) }, outcomes)
        assertEquals(initialSequence, handle.changes.sequence.value)
    }

    // spectra-scenario: shared-ledger-database / One order of a batch has been merged
    /** 驗證其中一筆在呼叫端不知情時被合併，整批都不寫入，並交出這些訂單目前的內容 */
    @Test
    fun updateStatus與updateReceiptStatus_有訂單剛被合併_整批不寫入並交出目前的內容() = runTest {
        // Given
        val orders = listOf("A1", "A2").map { create(makeOrder(it)) }
        repository.mergeOrders(OrderInput(makeOrder("M1"), emptyList()), listOf(orders[1])).valueOrFail()
        val current = listOf(orders[0], orders[1].copy(status = OrderStatus.MERGED))
        val seenOrders = orders.map { SeenOrder(it.id, it.status) }
        val initialSequence = handle.changes.sequence.value

        // When
        val statusOutcome = repository.updateStatus(seenOrders, OrderStatus.PURCHASED).valueOrFail()
        val receiptOutcome =
            repository.updateReceiptStatus(seenOrders[1], PaymentReceiptStatus.RECEIVED).valueOrFail()

        // Then
        assertEquals(OrderUpdateOutcome.Conflict(current), statusOutcome)
        assertEquals(OrderUpdateOutcome.Conflict(current.takeLast(1)), receiptOutcome)
        assertEquals(current + makeOrder("M1"), storedOrders())
        assertEquals(initialSequence, handle.changes.sequence.value)
    }

    // spectra-scenario: shared-ledger-database / Changing an order that is shown as merged
    /** 驗證呼叫端看到的就是已合併時，可以改掉它的狀態與收款狀態 */
    @Test
    fun updateStatus與updateReceiptStatus_看到的就是已合併_照樣寫入() = runTest {
        // Given
        val order = create(makeOrder("A1").copy(status = OrderStatus.MERGED))
        val seen = SeenOrder("A1", OrderStatus.MERGED)

        // When
        repository.updateReceiptStatus(seen, PaymentReceiptStatus.RECEIVED).valueOrFail()
        repository.updateStatus(listOf(seen), OrderStatus.PURCHASED).valueOrFail()

        // Then
        val expected =
            order.copy(status = OrderStatus.PURCHASED, paymentReceiptStatus = PaymentReceiptStatus.RECEIVED)
        assertEquals(listOf(expected), storedOrders())
    }

    // spectra-scenario: shared-ledger-database / Setting the status merged
    /** 驗證把狀態改成已合併時失敗，訂單不變 */
    @Test
    fun updateStatus_新的狀態是已合併_失敗且訂單不變() = runTest {
        // Given
        val order = create(makeOrder("A1"))

        // When
        val result = repository.updateStatus(listOf(SeenOrder("A1", order.status)), OrderStatus.MERGED)

        // Then
        assertEquals(PersistenceFailure.UnstorableValue("LedgerOrder", "A1", "status"), result.failureOrFail())
        assertEquals(listOf(order), storedOrders())
    }

    // spectra-scenario: order-merge / A source order changed after the draft was calculated
    // spectra-scenario: shared-ledger-database / A merge source changed
    /** 驗證計算合併結果之後有來源改過或刪除時，不新增合併後的訂單，並交出還存在的來源目前的內容 */
    @Test
    fun mergeOrders_有來源改過或刪除_不寫入並交出目前的來源() = runTest {
        // Given
        val sources = listOf("A1", "A2").map { create(makeOrder(it)) }
        val changed = sources[1].copy(notes = "changed elsewhere")
        repository.saveOrder(OrderInput(changed, emptyList()), base = sources[1]).valueOrFail()
        val merged = OrderInput(makeOrder("M1"), listOf(stage("1", "photo A")))

        // When
        val changedOutcome = repository.mergeOrders(merged, sources).valueOrFail()
        repository.removeOrder("A2").valueOrFail()
        val initialSequence = handle.changes.sequence.value
        val removedOutcome = repository.mergeOrders(merged, sources).valueOrFail()

        // Then
        assertEquals(OrderMergeOutcome.SourcesChanged(listOf(sources[0], changed)), changedOutcome)
        assertEquals(OrderMergeOutcome.SourcesChanged(listOf(sources[0])), removedOutcome)
        assertEquals(listOf(sources[0]), storedOrders())
        assertEquals(initialSequence, handle.changes.sequence.value)
        assertTrue(fileExists((merged.photos.single() as PhotoInput.Staged).path))
    }

    /** 驗證新編號已被使用而來源也改過時，回報編號已被使用，讓呼叫端先換編號 */
    @Test
    fun mergeOrders_編號已被使用而且來源改過_回報編號已被使用() = runTest {
        // Given
        val source = create(makeOrder("A1"))
        val existing = create(makeOrder("M1").copy(notes = "existing"))

        // When
        val outcome = repository
            .mergeOrders(OrderInput(makeOrder("M1"), emptyList()), listOf(source.copy(notes = "outdated")))
            .valueOrFail()

        // Then
        assertEquals(OrderMergeOutcome.IdentifierCollision("M1"), outcome)
        assertEquals(listOf(source, existing), storedOrders())
    }

    /** 驗證有一張照片檔的大小不符時，仍交出訂單與每張照片的雜湊和大小，照片依原本的順序 */
    @Test
    fun fetchCurrentOrder_有照片檔無法使用_仍交出訂單與全部照片的雜湊() = runTest {
        // Given
        val order = create(makeOrder("A1"), stage("1", "photo A"), stage("2", "photo B"))
        writeFile(photoPath("photo A"), "x".encodeToByteArray())

        // When
        val snapshot = repository.fetchCurrentOrder("A1").valueOrFail()

        // Then
        assertEquals(OrderSnapshot(order, listOf(photoRef("photo A"), photoRef("photo B"))), snapshot)
        assertTrue(repository.fetchOrderPhotos("A1") !is PersistenceResult.Success)
        assertNull(repository.fetchCurrentOrder("missing").valueOrFail())
    }

    /** 驗證來源列出合併後訂單自己的編號時略過它，新訂單不會變成已合併 */
    @Test
    fun mergeOrders_來源包含新訂單的編號_略過它() = runTest {
        // Given
        val source = create(makeOrder("A1"))
        val merged = makeOrder("M1")

        // When
        val outcome = repository.mergeOrders(OrderInput(merged, emptyList()), listOf(source, merged)).valueOrFail()

        // Then
        assertEquals(OrderMergeOutcome.Created, outcome)
        assertEquals(listOf(source.copy(status = OrderStatus.MERGED), merged), storedOrders())
    }

    /**
     * 新增一筆訂單，失敗時測試失敗
     *
     * @param order 要新增的訂單
     * @param photos 訂單的照片
     * @return [order]
     */
    private suspend fun create(order: LedgerOrder, vararg photos: PhotoInput): LedgerOrder {
        val outcome = repository.createOrder(OrderInput(order, photos.toList())).valueOrFail()
        assertEquals(OrderCreationOutcome.Created, outcome)
        return order
    }

    /**
     * 讀取全部訂單，失敗時測試失敗
     *
     * @return 訂單，不含照片
     */
    private suspend fun storedOrders(): List<LedgerOrder> = repository.fetchOrders().valueOrFail()

    /**
     * 讀取一筆訂單的照片內容
     *
     * @param orderId 訂單編號
     * @return 照片的內容，依顯示的順序
     */
    private suspend fun storedPhotos(orderId: String): List<String> =
        repository.fetchOrderPhotos(orderId).valueOrFail().map { readFile(it.path).decodeToString() }

    /**
     * 照片存好之後的雜湊與大小
     *
     * @param content 照片的內容
     * @return 照片參照
     */
    private fun photoRef(content: String): PhotoRef {
        val bytes = content.encodeToByteArray()
        return PhotoRef(sha256(bytes), bytes.size.toLong())
    }

    /**
     * 照片存好之後的檔案路徑
     *
     * @param content 照片的內容
     * @return 照片目錄裡以雜湊命名的路徑
     */
    private fun photoPath(content: String): String = "${ledger.location.photosDirectory}/${photoRef(content).sha256}"

    /**
     * 寫好一個照片暫存檔
     *
     * @param name 暫存檔的檔名
     * @param content 照片的內容
     * @return 指向這個檔案的照片
     */
    private fun stage(name: String, content: String): PhotoInput.Staged {
        val path = "${ledger.location.photoStagingDirectory}/$name"
        writeFile(path, content.encodeToByteArray())
        return PhotoInput.Staged(path)
    }

    /**
     * 在多個執行緒同時執行
     *
     * @param T 結果的型別
     * @param blocks 要同時執行的工作
     * @return 每個工作的結果，依傳入的順序
     */
    private suspend fun <T> inParallel(blocks: List<suspend () -> T>): List<T> = withContext(Dispatchers.Default) {
        coroutineScope { blocks.map { block -> async { block() } }.awaitAll() }
    }
}

/**
 * 每個欄位都有值的訂單
 *
 * @param id 訂單編號
 * @return 編號是 [id] 的訂單
 */
private fun makeDetailedOrder(id: String): LedgerOrder = RawOrder(
    id = id,
    customerName = "Customer",
    customerInitials = "CU",
    customerTier = "vip",
    status = "purchased",
    currency = "JPY",
    dateEpochMillis = 1_700_000_000_123,
    items = listOf(RawOrderItem("I1", "item", quantity = 2, unitPrice = "1200")),
    itemCost = "801",
    domesticShipping = "60",
    internationalShipping = "120.5",
    foreignDomesticShipping = "30",
    chargedAmount = "1500",
    cardlessDeductionAmount = "40",
    cardlessSupplementAmount = "25",
    orderSource = "source",
    categories = listOf("Snacks", "Tea"),
    paymentMethod = "method",
    notes = "notes",
    reconciliationStatus = "reconciled",
    campaignNames = listOf("campaign"),
    paymentReceiptStatus = "received",
    mergedSourceIds = listOf("M1"),
    feeEntries = listOf(RawOrderFeeEntry("fee", "rate", "chargedAmount", "roundUp", "0.015", "orderSource")),
).toLedgerOrder().valueOrFail()

/**
 * 各改一個欄位的基底
 *
 * @param order 原本的訂單，商品與費用各有一筆
 * @return 改過的欄位名稱與基底；商品與費用的欄位以清單的名稱開頭
 */
private fun basesWithOneChange(order: RawOrder): List<Pair<String, RawOrder>> {
    val item = order.items.single()
    val fee = order.feeEntries.single()
    val items = listOf(
        "items.id" to item.copy(id = "I2"),
        "items.name" to item.copy(name = "other"),
        "items.quantity" to item.copy(quantity = 3),
        "items.unitPrice" to item.copy(unitPrice = "1200.01"),
    ).map { (field, changed) -> field to order.copy(items = listOf(changed)) }
    val fees = listOf(
        "feeEntries.name" to fee.copy(name = "other"),
        "feeEntries.calculation" to fee.copy(calculation = "fixedAmount"),
        "feeEntries.rateBase" to fee.copy(rateBase = "foreignCardPayment"),
        "feeEntries.rounding" to fee.copy(rounding = "roundDown"),
        "feeEntries.value" to fee.copy(value = "0.016"),
        "feeEntries.origin" to fee.copy(origin = "paymentMethod"),
    ).map { (field, changed) -> field to order.copy(feeEntries = listOf(changed)) }
    return items + fees + listOf(
        "customerName" to order.copy(customerName = "Other"),
        "customerInitials" to order.copy(customerInitials = "OT"),
        "customerTier" to order.copy(customerTier = "new"),
        "status" to order.copy(status = "shipping"),
        "currency" to order.copy(currency = "USD"),
        "dateEpochMillis" to order.copy(dateEpochMillis = order.dateEpochMillis + 1),
        "items" to order.copy(items = emptyList()),
        "itemCost" to order.copy(itemCost = "802"),
        "domesticShipping" to order.copy(domesticShipping = "61"),
        "internationalShipping" to order.copy(internationalShipping = "120.51"),
        "foreignDomesticShipping" to order.copy(foreignDomesticShipping = "31"),
        "chargedAmount" to order.copy(chargedAmount = "1501"),
        "cardlessDeductionAmount" to order.copy(cardlessDeductionAmount = "41"),
        "cardlessSupplementAmount" to order.copy(cardlessSupplementAmount = "26"),
        "orderSource" to order.copy(orderSource = "other"),
        "categories" to order.copy(categories = order.categories.reversed()),
        "paymentMethod" to order.copy(paymentMethod = "other"),
        "notes" to order.copy(notes = "other"),
        "reconciliationStatus" to order.copy(reconciliationStatus = "other"),
        "campaignNames" to order.copy(campaignNames = emptyList()),
        "paymentReceiptStatus" to order.copy(paymentReceiptStatus = "pending"),
        "mergedSourceIds" to order.copy(mergedSourceIds = emptyList()),
        "feeEntries" to order.copy(feeEntries = emptyList()),
    )
}

/**
 * 從資料類別的文字表示取得欄位名稱
 *
 * @param record 資料類別；欄位值不可以含有 `=`
 * @return 欄位名稱，依宣告的順序
 */
internal fun fieldNames(record: Any): List<String> =
    Regex("(\\w+)=").findAll(record.toString()).map { it.groupValues[1] }.toList()
