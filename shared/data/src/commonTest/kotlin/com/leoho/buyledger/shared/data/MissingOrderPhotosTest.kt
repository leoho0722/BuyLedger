@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.photo.OrderPhotoFile
import com.leoho.buyledger.shared.data.photo.PhotoInput
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.time.Clock
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem

/** 照片的列還在而檔案遺失時的讀寫，例如從不含照片的備份還原之後；以真實檔案執行 */
class MissingOrderPhotosTest {

    /** 測試用的暫存帳本，資料庫與照片都放在它的目錄裡 */
    private val ledger = TemporaryLedger()

    /** 以真實檔案執行的 [DatabaseHandle] */
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    /** 以 [handle] 建立的 [OrderRepository] */
    private val repository = makeOrderRepository(handle)

    /** 測試用的第一張照片內容 */
    private val photoA = "photo A".encodeToByteArray()

    /** 測試用的第二張照片內容，大小和 [photoA] 不同 */
    private val photoB = "photo B, larger".encodeToByteArray()

    /** 刪除暫存帳本的目錄 */
    @AfterTest
    fun deleteFiles() {
        ledger.delete()
    }

    // spectra-scenario: shared-ledger-database / One of two photo files was deleted
    /** 驗證第二張照片的檔案被刪除後，清單仍有兩張而只有第二張標記遺失，讀取它的檔案時失敗並指出訂單與雜湊 */
    @Test
    fun fetchOrderPhotos_第二張的檔案被刪除_列出兩張並標記第二張遺失() = runTest {
        // Given
        handle.create(ledger.location)
        createOrder("A1", stage("1", photoA), stage("2", photoB))
        deletePhoto(photoB)

        // When
        val photos = repository.fetchOrderPhotos("A1").valueOrFail()
        val failure = repository.fetchPhotoFiles("A1").failureOrFail()

        // Then
        assertEquals(listOf(stored(photoA), missing(photoB)), photos)
        assertContentEquals(photoA, readFile(photoPath(photoA)))
        assertEquals(PersistenceFailure.PhotoCorruption("A1", sha256(photoB)), failure)
        handle.close()
    }

    /** 驗證照片檔的大小和紀錄不同時也標記遺失 */
    @Test
    fun fetchOrderPhotos_檔案的大小不符_標記遺失() = runTest {
        // Given
        handle.create(ledger.location)
        createOrder("A1", stage("1", photoA))
        writeFile(photoPath(photoA), photoA.copyOf(photoA.size - 1))

        // When
        val photos = repository.fetchOrderPhotos("A1").valueOrFail()

        // Then
        assertEquals(listOf(missing(photoA)), photos)
        handle.close()
    }

    // spectra-scenario: shared-ledger-database / After a restore without photo files
    /** 驗證照片目錄整個不在時，開啟並清理照片之後兩張照片的列都還在，都標記遺失 */
    @Test
    fun fetchOrderPhotos_還原後沒有照片目錄_列都還在而且都標記遺失() = runTest {
        // Given
        handle.create(ledger.location)
        createOrder("A1", stage("1", photoA), stage("2", photoB))
        handle.close()
        listOf(photoA, photoB).forEach(::deletePhoto)
        SystemFileSystem.delete(Path(ledger.location.photoStagingDirectory))
        SystemFileSystem.delete(Path(ledger.location.photosDirectory))

        // When
        val openResult = handle.openExisting(ledger.location)
        handle.cleanUpPhotos().valueOrFail()
        val photos = repository.fetchOrderPhotos("A1").valueOrFail()

        // Then
        assertEquals(OpenDatabaseResult.Opened, openResult)
        assertEquals(listOf(missing(photoA), missing(photoB)), photos)
        handle.close()
    }

    // spectra-scenario: shared-ledger-database / Changing the status of an order with a missing photo
    /** 驗證更改狀態時不動遺失照片的列 */
    @Test
    fun updateStatus_照片遺失_照片的列不變() = runTest {
        // Given
        handle.create(ledger.location)
        createOrder("A1", stage("1", photoA))
        deletePhoto(photoA)
        val seen = SeenOrder("A1", makeOrder("A1").status)

        // When
        val outcome = repository.updateStatus(listOf(seen), OrderStatus.SHIPPING).valueOrFail()

        // Then
        assertEquals(OrderUpdateOutcome.Updated(listOf(makeOrder("A1").copy(status = OrderStatus.SHIPPING))), outcome)
        assertEquals(listOf(missing(photoA)), repository.fetchOrderPhotos("A1").valueOrFail())
        handle.close()
    }

    // spectra-scenario: shared-ledger-database / Adding a photo to an order with a missing photo
    /** 驗證沿用遺失的照片並加上新照片時存檔成功，遺失的照片保留原本的雜湊與大小，新照片的檔案存在 */
    @Test
    fun saveOrderPersistingPhotos_沿用遺失的照片並加一張_兩張都保留() = runTest {
        // Given
        handle.create(ledger.location)
        createOrder("A1", stage("1", photoA))
        deletePhoto(photoA)
        val edited = OrderInput(makeOrder("A1"), listOf(PhotoInput.Stored(sha256(photoA)), stage("2", photoB)))

        // When
        val outcome = repository
            .saveOrderPersistingPhotos(edited, makeOrder("A1"), basePhotoHashes = listOf(sha256(photoA)))
            .valueOrFail()

        // Then
        assertEquals(OrderSaveOutcome.Saved, outcome)
        assertEquals(listOf(missing(photoA), stored(photoB)), repository.fetchOrderPhotos("A1").valueOrFail())
        assertContentEquals(photoB, readFile(photoPath(photoB)))
        handle.close()
    }

    /** 驗證刪除遺失的照片後存檔成功，其餘照片保留 */
    @Test
    fun saveOrderPersistingPhotos_刪除遺失的照片_其餘照片保留() = runTest {
        // Given
        handle.create(ledger.location)
        createOrder("A1", stage("1", photoA), stage("2", photoB))
        deletePhoto(photoB)
        val edited = OrderInput(makeOrder("A1"), listOf(PhotoInput.Stored(sha256(photoA))))

        // When
        val outcome = repository
            .saveOrderPersistingPhotos(edited, makeOrder("A1"), listOf(photoA, photoB).map(::sha256))
            .valueOrFail()

        // Then
        assertEquals(OrderSaveOutcome.Saved, outcome)
        assertEquals(listOf(stored(photoA)), repository.fetchOrderPhotos("A1").valueOrFail())
        handle.close()
    }

    // spectra-scenario: shared-ledger-database / Merging an order with a missing photo
    /** 驗證合併時保留來源遺失的照片，合併成功，合併後的訂單有這張照片的列並標記遺失 */
    @Test
    fun mergeOrders_保留來源遺失的照片_合併成功並標記遺失() = runTest {
        // Given
        handle.create(ledger.location)
        createOrder("A1", stage("1", photoA))
        createOrder("A2")
        deletePhoto(photoA)
        val merged = OrderInput(makeOrder("M1"), listOf(PhotoInput.Stored(sha256(photoA))))

        // When
        val outcome = repository.mergeOrders(merged, sources = listOf("A1", "A2").map(::makeOrder)).valueOrFail()

        // Then
        assertEquals(OrderMergeOutcome.Created, outcome)
        assertEquals(listOf(missing(photoA)), repository.fetchOrderPhotos("M1").valueOrFail())
        // 來源訂單保留自己的照片
        assertEquals(listOf(missing(photoA)), repository.fetchOrderPhotos("A1").valueOrFail())
        handle.close()
    }

    /**
     * 新增一筆訂單，失敗時測試失敗
     *
     * @param id 訂單編號
     * @param photos 訂單的照片
     */
    private suspend fun createOrder(id: String, vararg photos: PhotoInput) {
        val outcome = repository.createOrder(OrderInput(makeOrder(id), photos.toList())).valueOrFail()
        assertEquals(OrderCreationOutcome.Created, outcome)
    }

    /**
     * 寫好一個照片暫存檔
     *
     * @param name 暫存檔的檔名
     * @param content 照片的內容
     * @return 指向這個檔案的照片
     */
    private fun stage(name: String, content: ByteArray): PhotoInput.Staged {
        val path = "${ledger.location.photoStagingDirectory}/$name"
        writeFile(path, content)
        return PhotoInput.Staged(path)
    }

    /**
     * 刪除照片目錄中這張照片的檔案
     *
     * @param photo 照片的內容
     */
    private fun deletePhoto(photo: ByteArray) {
        SystemFileSystem.delete(Path(photoPath(photo)))
    }

    /**
     * 照片檔的路徑
     *
     * @param photo 照片的內容
     * @return 照片目錄裡以雜湊命名的路徑
     */
    private fun photoPath(photo: ByteArray): String = "${ledger.location.photosDirectory}/${sha256(photo)}"

    /**
     * 檔案存在的照片
     *
     * @param photo 照片的內容
     * @return 讀取清單時預期的內容
     */
    private fun stored(photo: ByteArray) = OrderPhotoFile(photoRef(photo), photoPath(photo))

    /**
     * 檔案遺失的照片
     *
     * @param photo 照片的內容
     * @return 讀取清單時預期的內容
     */
    private fun missing(photo: ByteArray) = OrderPhotoFile(photoRef(photo), path = null)

    /**
     * 照片存好之後的雜湊與大小
     *
     * @param photo 照片的內容
     * @return 照片參照
     */
    private fun photoRef(photo: ByteArray) = PhotoRef(sha256(photo), photo.size.toLong())
}
