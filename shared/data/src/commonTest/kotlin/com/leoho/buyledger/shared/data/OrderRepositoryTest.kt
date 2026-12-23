@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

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

/** 對照檔沒有的行為：照片檔的去向；其餘由 `RepositoryScenariosParity` 驗證 */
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
