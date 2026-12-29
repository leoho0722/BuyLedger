@file:OptIn(ExperimentalCoroutinesApi::class, LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.photo.PhotoInput
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.async
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertTrue
import kotlin.time.Clock

/** 對照檔沒有的行為：照片檔的去向，以及訂單已經在別處改過時不寫入；其餘由 `RepositoryScenariosParity` 驗證 */
class OrderRepositoryTest {

    /** 測試用的暫存帳本，資料庫與照片都放在它的目錄裡 */
    private val ledger = TemporaryLedger()

    /** 以真實檔案執行的 [DatabaseHandle] */
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    /** 以 [handle] 建立的 [OrderRepository] */
    private val repository = makeOrderRepository(handle)

    /** 測試用的第一張照片內容 */
    private val photoA = "photo A".encodeToByteArray()

    /** 測試用的第二張照片內容 */
    private val photoB = "photo B".encodeToByteArray()

    /** 刪除暫存帳本的目錄 */
    @AfterTest
    fun deleteFiles() {
        ledger.delete()
    }

    /** 驗證訂單已存在時，傳入的新照片不使用，保留原本的照片，並刪除沒有用到的暫存檔 */
    @Test
    fun saveOrder_訂單已存在又傳入新照片_保留原本的照片並刪除暫存檔() = runTest {
        // Given
        handle.create(ledger.location)
        repository.createOrder(OrderInput(makeOrder("A1"), listOf(stage("1", photoA)))).valueOrFail()
        val ignored = stage("2", photoB)

        // When
        val edited = OrderInput(makeOrder("A1").copy(notes = "new"), listOf(ignored))
        val outcome = repository.saveOrder(edited, base = makeOrder("A1")).valueOrFail()

        // Then
        assertEquals(OrderSaveOutcome.Saved, outcome)
        assertEquals(
            "new",
            repository
                .fetchOrders()
                .valueOrFail()
                .single()
                .notes,
        )
        assertEquals(listOf(sha256(photoA)), photoHashes("A1"))
        assertFalse(fileExists(ignored.path))
    }

    /** 驗證訂單物件自己帶的照片不會被使用，只採用另外交出的照片，已存在的訂單保留原本的照片 */
    @Test
    fun 寫入訂單_訂單內容帶有照片_只使用另外交出的照片() = runTest {
        // Given
        handle.create(ledger.location)
        fun input(id: String, vararg photos: PhotoInput): OrderInput {
            val ignored = PhotoRef(sha256("ignored".encodeToByteArray()), byteCount = 7)
            return OrderInput(makeOrder(id).copy(photos = listOf(ignored)), photos.toList())
        }

        // When
        repository.createOrder(input("A1", stage("1", photoA))).valueOrFail()
        repository.saveOrder(input("A1"), base = makeOrder("A1")).valueOrFail()
        repository.createOrder(input("A2")).valueOrFail()
        repository
            .saveOrderPersistingPhotos(input("A2", stage("2", photoB)), makeOrder("A2"), basePhotoHashes = emptyList())
            .valueOrFail()
        repository.mergeOrders(input("A3"), sources = listOf(makeOrder("A1"))).valueOrFail()

        // Then
        val expected = mapOf(
            "A1" to listOf(sha256(photoA)),
            "A2" to listOf(sha256(photoB)),
            "A3" to emptyList(),
        )
        assertEquals(expected, expected.mapValues { (id, _) -> photoHashes(id) })
    }

    /** 驗證交出已保存的照片當作暫存檔時寫入失敗，訂單與照片都不變，正本也不會被刪除 */
    @Test
    fun saveOrder_沒有用到的照片是已保存的照片_失敗且訂單與照片都不變() = runTest {
        // Given
        handle.create(ledger.location)
        repository.createOrder(OrderInput(makeOrder("A1"), listOf(stage("1", photoA)))).valueOrFail()
        val storedPath = repository
            .fetchPhotoFiles("A1")
            .valueOrFail()
            .single()
            .path

        // When
        val edited = OrderInput(makeOrder("A1").copy(notes = "new"), listOf(PhotoInput.Staged(storedPath)))
        val failure = repository.saveOrder(edited, base = makeOrder("A1")).failureOrFail()

        // Then
        assertIs<PersistenceFailure.SaveFailed>(failure)
        assertEquals(
            "",
            repository
                .fetchOrders()
                .valueOrFail()
                .single()
                .notes,
        )
        assertEquals(listOf(sha256(photoA)), photoHashes("A1"))
    }

    // spectra-scenario: persistence-error-contract / A domain write exposes a mapped storage failure / Order save failure
    // spectra-scenario: persistence-error-contract / A domain write exposes a mapped storage failure
    /** 驗證其中一張暫存檔不存在時寫入失敗，訂單與照片都不變，其餘的暫存檔仍在原處 */
    @Test
    fun saveOrderPersistingPhotos_有一張暫存檔不存在_訂單與照片都不變() = runTest {
        // Given
        handle.create(ledger.location)
        repository.createOrder(OrderInput(makeOrder("A1"), listOf(stage("1", photoA)))).valueOrFail()
        val staged = stage("2", photoB)
        val missing = PhotoInput.Staged("${ledger.location.photoStagingDirectory}/missing")
        val edited = OrderInput(makeOrder("A1").copy(notes = "new"), listOf(staged, missing))

        // When
        val failure = repository
            .saveOrderPersistingPhotos(edited, makeOrder("A1"), basePhotoHashes = listOf(sha256(photoA)))
            .failureOrFail()

        // Then
        assertIs<PersistenceFailure.SaveFailed>(failure)
        assertEquals(
            "",
            repository
                .fetchOrders()
                .valueOrFail()
                .single()
                .notes,
        )
        assertEquals(listOf(sha256(photoA)), photoHashes("A1"))
        assertTrue(fileExists(staged.path))
    }

    // spectra-scenario: order-photo-attachments / Collection read from the shared database opens no photo file
    /** 驗證讀取全部訂單時不開啟照片檔：檔案都刪除之後仍讀得到訂單，內容不含照片 */
    @Test
    fun fetchOrders_照片檔都刪除_仍讀出不含照片的訂單() = runTest {
        // Given
        handle.create(ledger.location)
        val order = makeOrder("A1")
        repository.createOrder(OrderInput(order, listOf(stage("1", photoA), stage("2", photoB)))).valueOrFail()
        repository.fetchPhotoFiles("A1").valueOrFail().forEach { SystemFileSystem.delete(Path(it.path)) }

        // When
        val orders = repository.fetchOrders().valueOrFail()

        // Then
        assertEquals(listOf(order), orders)
    }

    // spectra-scenario: order-batch-status-update / Single persistence for a multi-order batch
    // spectra-scenario: order-batch-status-update / Failed batch changes nothing
    /** 驗證批次改四筆訂單的狀態時只寫入一次；最後一筆寫不進去時四筆都不變，也不通知其他畫面重新讀取 */
    @Test
    fun updateStatus_四筆訂單_只寫入一次而失敗時都不變() = runTest {
        // Given
        val memory = makeMemoryLedger()
        val repository = makeOrderRepository(memory.handle)
        val orders = (1..4).map { makeOrder("A$it") }
        orders.forEach { repository.createOrder(OrderInput(it, emptyList())).valueOrFail() }
        val initialSequence = memory.handle.changes.sequence.value

        // When
        repository.updateStatus(orders.map { SeenOrder(it.id, it.status) }, OrderStatus.SHIPPING).valueOrFail()
        val updated = repository.fetchOrders().valueOrFail()
        val updatedSequence = memory.handle.changes.sequence.value
        memory.execute(
            "CREATE TRIGGER RejectLastOrder BEFORE UPDATE ON LedgerOrder WHEN OLD.id = 'A4' " +
                "BEGIN SELECT RAISE(ABORT, 'rejected'); END",
        )
        repository.updateStatus(updated.map { SeenOrder(it.id, it.status) }, OrderStatus.ARRIVED).failureOrFail()

        // Then
        assertEquals(orders.map { it.copy(status = OrderStatus.SHIPPING) }, updated.sortedBy { it.id })
        assertEquals(initialSequence + 1, updatedSequence)
        assertEquals(updated, repository.fetchOrders().valueOrFail())
        assertEquals(updatedSequence, memory.handle.changes.sequence.value)
    }

    // spectra-scenario: order-merge / Persistence failure leaves no partial merge
    // spectra-scenario: order-write-ordering / A failed merge leaves the source orders untouched
    // spectra-scenario: order-write-ordering / Another order changes while a merge is being saved
    // spectra-scenario: order-write-ordering / Presented ledger survives a relaunch unchanged
    /** 驗證合併等待寫入時其他訂單改過，之後合併失敗，仍沒有合併後的訂單、來源不變而且保留那筆修改，重新開啟後相同 */
    @Test
    fun mergeOrders_寫入失敗_來源不變且其他訂單的修改保留() = runTest {
        // Given
        handle.create(ledger.location)
        val writer = makeLedgerWriter(handle, StandardTestDispatcher(testScheduler))
        val repository = makeOrderRepository(handle, writer)
        val sources = listOf("A1", "A2").map(::makeOrder)
        (sources + makeOrder("A3")).forEach { repository.createOrder(OrderInput(it, emptyList())).valueOrFail() }
        val missing = PhotoInput.Staged("${ledger.location.photoStagingDirectory}/missing")
        val changed = makeOrder("A3").copy(notes = "changed")
        val running = CompletableDeferred<Unit>()
        launch {
            writer.write {
                running.await()
                PersistenceResult.Success(LedgerCommit.unchanged(Unit))
            }
        }

        // When
        val change = async { repository.saveOrder(OrderInput(changed, emptyList()), base = makeOrder("A3")) }
        val merge = async { repository.mergeOrders(OrderInput(makeOrder("M1"), listOf(missing)), sources) }
        runCurrent()
        val hasFinishedBeforeRelease = change.isCompleted || merge.isCompleted
        running.complete(Unit)
        change.await().valueOrFail()
        val failure = merge.await().failureOrFail()
        val presented = repository.fetchOrders().valueOrFail()
        handle.close()
        handle.openExisting(ledger.location)

        // Then
        assertFalse(hasFinishedBeforeRelease)
        assertIs<PersistenceFailure.SaveFailed>(failure)
        assertEquals((sources + changed).associateBy { it.id }, presented.associateBy { it.id })
        assertEquals(presented, repository.fetchOrders().valueOrFail())
    }

    // spectra-scenario: order-photo-attachments / Photos survive app relaunch
    /** 驗證存了兩張照片的訂單在資料庫關閉並重新開啟後，依原順序讀回相同的照片內容 */
    @Test
    fun createOrder_存兩張照片後重新開啟_讀回相同的照片() = runTest {
        // Given
        handle.create(ledger.location)
        val photos = listOf(stage("1", photoA), stage("2", photoB))
        repository.createOrder(OrderInput(makeOrder("A1"), photos)).valueOrFail()

        // When
        handle.close()
        val reopened = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)
        assertEquals(OpenDatabaseResult.Opened, reopened.openExisting(ledger.location))
        val stored = makeOrderRepository(reopened).fetchOrderPhotos("A1").valueOrFail()

        // Then
        assertEquals(
            listOf(photoA.decodeToString(), photoB.decodeToString()),
            stored.map { readFile(assertNotNull(it.path)).decodeToString() },
        )
        reopened.close()
    }

    /**
     * 把 [content] 寫進暫存目錄裡名為 [name] 的檔案
     *
     * @param name 暫存檔的檔名
     * @param content 檔案內容
     * @return 指向這個檔案的暫存檔輸入
     */
    private fun stage(name: String, content: ByteArray): PhotoInput.Staged {
        val path = "${ledger.location.photoStagingDirectory}/$name"
        writeFile(path, content)
        return PhotoInput.Staged(path)
    }

    /**
     * 讀出的照片檔的雜湊，由檔案內容重算
     *
     * @param orderId 訂單編號
     * @return 照片的雜湊，依訂單中照片的順序
     */
    private suspend fun photoHashes(orderId: String): List<String> =
        repository.fetchPhotoFiles(orderId).valueOrFail().map { sha256(readFile(it.path)) }
}
