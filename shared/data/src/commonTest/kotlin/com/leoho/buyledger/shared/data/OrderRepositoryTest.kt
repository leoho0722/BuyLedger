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
        repository.saveOrder(OrderInput(makeOrder("A1").copy(notes = "new"), listOf(ignored))).valueOrFail()

        // Then
        assertEquals("new", repository.fetchOrders().valueOrFail().single().notes)
        assertEquals(listOf(sha256(photoA)), photoHashes("A1"))
        assertFalse(fileExists(ignored.path))
    }

    // spectra-scenario: shared-ledger-database / A batch repeats a new identifier
    /** 驗證同一批有重複的新編號時，以後面的內容與照片為準，兩個暫存檔都不再存在 */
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

    /** 驗證交出已保存的照片當作暫存檔時寫入失敗，訂單與照片都不變，正本也不會被刪除 */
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
        val failure = repository.saveOrderPersistingPhotos(edited).failureOrFail()

        // Then
        assertIs<PersistenceFailure.SaveFailed>(failure)
        assertEquals("", repository.fetchOrders().valueOrFail().single().notes)
        assertEquals(listOf(sha256(photoA)), photoHashes("A1"))
        assertTrue(fileExists(staged.path))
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
        repository.fetchOrderPhotos(orderId).valueOrFail().map { sha256(readFile(it.path)) }
}
