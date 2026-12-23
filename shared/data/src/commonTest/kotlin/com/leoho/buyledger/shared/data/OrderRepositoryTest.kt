@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.photo.PhotoInput
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertTrue
import kotlin.time.Clock
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest

/**
 * 對照檔沒有的行為：照片檔的去向，以及同一批有重複的新編號；其餘由 `RepositoryScenariosParity` 驗證
 *
 * iOS 的資料表沒有唯一性限制，重複的新編號會存成兩筆；這裡的編號是主鍵，只留後面的一筆
 */
class OrderRepositoryTest {

    private val ledger = TemporaryLedger()
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)
    private val repository = OrderRepository(handle)

    private val photoA = "photo A".encodeToByteArray()
    private val photoB = "photo B".encodeToByteArray()

    @AfterTest
    fun deleteFiles() {
        ledger.delete()
    }

    @Test
    fun saveOrder_訂單已存在又傳入新照片_保留原本的照片並刪除暫存檔() = runTest {
        // Given
        handle.create(ledger.location)
        repository.createOrder(OrderInput(makeOrder("A1"), listOf(stage("1", photoA)))).valueOrFail()
        val ignored = stage("2", photoB)

        // When
        repository.saveOrder(OrderInput(makeOrder("A1").copy(notes = "new"), listOf(ignored))).valueOrFail()

        // Then
        assertEquals("new", repository.fetchOrders().valueOrFail().single().notes)
        assertEquals(listOf(sha256(photoA)), photoHashes("A1"))
        assertFalse(fileExists(ignored.path))
    }

    // spectra-scenario: shared-ledger-database / A batch repeats a new identifier
    @Test
    fun saveOrders_同一個編號出現兩次_以後面的內容與照片為準() = runTest {
        // Given
        handle.create(ledger.location)
        val photos = listOf(stage("1", photoA), stage("2", photoB))
        val inputs = photos.mapIndexed { index, photo ->
            OrderInput(makeOrder("A1").copy(notes = "$index"), listOf(photo))
        }

        // When
        repository.saveOrders(inputs).valueOrFail()

        // Then
        assertEquals("1", repository.fetchOrders().valueOrFail().single().notes)
        assertEquals(listOf(sha256(photoB)), photoHashes("A1"))
        assertEquals(emptyList(), photos.filter { fileExists(it.path) })
    }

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
        repository.saveOrder(input("A1")).valueOrFail()
        repository.saveOrder(input("A2")).valueOrFail()
        repository.saveOrderPersistingPhotos(input("A3", stage("3", photoB))).valueOrFail()
        repository.mergeOrders(input("A4"), consumedIds = listOf("A1")).valueOrFail()

        // Then
        val expected = mapOf(
            "A1" to listOf(sha256(photoA)),
            "A2" to emptyList(),
            "A3" to listOf(sha256(photoB)),
            "A4" to emptyList(),
        )
        assertEquals(expected, expected.mapValues { (id, _) -> photoHashes(id) })
    }

    @Test
    fun saveOrder_沒有用到的照片是已保存的照片_失敗且訂單與照片都不變() = runTest {
        // Given
        handle.create(ledger.location)
        repository.createOrder(OrderInput(makeOrder("A1"), listOf(stage("1", photoA)))).valueOrFail()
        val storedPath = repository.fetchOrderPhotos("A1").valueOrFail().single().path

        // When
        val edited = OrderInput(makeOrder("A1").copy(notes = "new"), listOf(PhotoInput.Staged(storedPath)))
        val failure = repository.saveOrder(edited).failureOrFail()

        // Then
        assertIs<PersistenceFailure.SaveFailed>(failure)
        assertEquals("", repository.fetchOrders().valueOrFail().single().notes)
        assertEquals(listOf(sha256(photoA)), photoHashes("A1"))
    }

    @Test
    fun saveOrderPersistingPhotos_有一張暫存檔不存在_訂單與照片都不變() = runTest {
        // Given
        handle.create(ledger.location)
        repository.createOrder(OrderInput(makeOrder("A1"), listOf(stage("1", photoA)))).valueOrFail()
        val staged = stage("2", photoB)
        val missing = PhotoInput.Staged("${ledger.location.photoStagingDirectory}/missing")
        val edited = OrderInput(makeOrder("A1").copy(notes = "new"), listOf(staged, missing))

        // When
        val failure = repository.saveOrderPersistingPhotos(edited).failureOrFail()

        // Then
        assertIs<PersistenceFailure.SaveFailed>(failure)
        assertEquals("", repository.fetchOrders().valueOrFail().single().notes)
        assertEquals(listOf(sha256(photoA)), photoHashes("A1"))
        assertTrue(fileExists(staged.path))
    }

    private fun stage(name: String, content: ByteArray): PhotoInput.Staged {
        val path = "${ledger.location.photoStagingDirectory}/$name"
        writeFile(path, content)
        return PhotoInput.Staged(path)
    }

    /** 讀出的照片檔的雜湊，由檔案內容重算 */
    private suspend fun photoHashes(orderId: String): List<String> =
        repository.fetchOrderPhotos(orderId).valueOrFail().map { sha256(readFile(it.path)) }
}
