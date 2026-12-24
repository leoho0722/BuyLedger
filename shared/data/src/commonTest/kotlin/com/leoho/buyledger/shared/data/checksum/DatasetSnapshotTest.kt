@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data.checksum

import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.OpenDatabaseResult
import com.leoho.buyledger.shared.data.OrderInput
import com.leoho.buyledger.shared.data.OrderRepository
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.TemporaryLedger
import com.leoho.buyledger.shared.data.failureOrFail
import com.leoho.buyledger.shared.data.fileDriverFactory
import com.leoho.buyledger.shared.data.fileExists
import com.leoho.buyledger.shared.data.makeCampaign
import com.leoho.buyledger.shared.data.makeOrder
import com.leoho.buyledger.shared.data.photo.PhotoInput
import com.leoho.buyledger.shared.data.records.CampaignRecords
import com.leoho.buyledger.shared.data.records.LookupRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.data.sha256
import com.leoho.buyledger.shared.data.valueOrFail
import com.leoho.buyledger.shared.data.writeFile
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertTrue
import kotlin.time.Clock
import kotlin.time.Instant
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.job
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runTest
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem

/** 讀出快照、檢查照片與計算分開執行時的行為 */
class DatasetSnapshotTest {

    private val ledger = TemporaryLedger()
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)
    private val checksum = DatasetChecksum(handle)

    @AfterTest
    fun deleteFiles() {
        ledger.delete()
    }

    // region 快照與計算

    @Test
    fun report_一般帳本的快照_和compute的結果相同() = runTest {
        // Given
        handle.create(ledger.location)
        handle.write { database ->
            LookupRecords(database).insertCategory("Tea")
            CampaignRecords(database).insert(makeCampaign("C1"))
        }.valueOrFail()
        save(makeOrder("A1").copy(photos = listOf(savePhoto("photo A"))), makeOrder("A2"))

        // When
        val dataset = snapshot()
        val damaged = checksum.checkPhotos(dataset, PhotoCheck.CONTENT).valueOrFail()
        val report = checksum.report(dataset, damaged)
        val computed = checksum.compute(PhotoCheck.CONTENT).valueOrFail()

        // Then
        assertEquals(computed, report)
        assertNotNull(report.checksum)
        assertEquals(listOf("Tea", "C1", "A1", "A2"), report.records.map { it.key })
    }

    @Test
    fun report_空帳本的快照_和compute相同且checksum是空內容的雜湊() = runTest {
        // Given
        handle.create(ledger.location)

        // When
        val report = checksum.report(snapshot(), emptyList())
        val computed = checksum.compute(PhotoCheck.SIZE).valueOrFail()

        // Then
        assertEquals(computed, report)
        assertEquals("e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855", report.checksum)
        assertEquals(emptyList(), report.records)
    }

    @Test
    fun readSnapshot_同一個開團有兩筆提醒_兩筆都在() = runTest {
        // Given
        handle.create(ledger.location)
        handle.write { database ->
            val campaigns = CampaignRecords(database)
            campaigns.insert(makeCampaign("C1"))
            campaigns.insert(CampaignReminderLink("C1", "event-1", Instant.fromEpochMilliseconds(1_000)))
            campaigns.insert(CampaignReminderLink("C1", "event-2", Instant.fromEpochMilliseconds(2_000)))
        }.valueOrFail()

        // When
        val links = snapshot().reminderLinks

        // Then
        assertEquals(listOf("event-1", "event-2"), links.map { it.eventIdentifier })
    }

    @Test
    fun hashes_字串欄位_是該欄位JSON的SHA256() {
        // Given
        val fields = DatasetFields("name" to "A")

        // When
        val hashes = fields.hashes()

        // Then
        assertEquals(listOf("name" to "798640599597df7a8daa32b1132f07850a68b5e71bd295650399a38074f52804"), hashes)
    }

    // endregion

    // region 照片檢查

    @Test
    fun checkPhotos_檢查途中刪除訂單_刪除不等檢查結束就完成且不算毀損() = runTest {
        // Given
        handle.create(ledger.location)
        val photoA = savePhoto("photo A")
        val photoB = savePhoto("photo B")
        save(makeOrder("A1").copy(photos = listOf(photoA)), makeOrder("A2").copy(photos = listOf(photoB)))
        val dataset = snapshot()
        var removal: PersistenceResult<Unit>? = null

        // When
        val result = checksum.checkPhotos(dataset, PhotoCheck.SIZE) { checked ->
            if (checked == photoA) removal = OrderRepository(handle).removeOrder("A2")
        }

        // Then
        assertEquals(PersistenceResult.Success(Unit), removal)
        assertFalse(fileExists(path(photoB)))
        assertEquals(emptyList(), result.valueOrFail())
    }

    @Test
    fun checkPhotos_照片在檢查途中換掉_不算毀損() = runTest {
        // Given
        handle.create(ledger.location)
        val photoA = savePhoto("photo A")
        val photoB = savePhoto("photo B")
        save(makeOrder("A1").copy(photos = listOf(photoA)), makeOrder("A2").copy(photos = listOf(photoB)))
        val dataset = snapshot()
        val stagingPath = "${ledger.location.photoStagingDirectory}/1"
        writeFile(stagingPath, "photo C".encodeToByteArray())
        var replacement: PersistenceResult<Unit>? = null

        // When
        val result = checksum.checkPhotos(dataset, PhotoCheck.SIZE) { checked ->
            if (checked == photoA) {
                val input = OrderInput(makeOrder("A2"), listOf(PhotoInput.Staged(stagingPath)))
                replacement = OrderRepository(handle).saveOrderPersistingPhotos(input)
            }
        }

        // Then
        assertEquals(PersistenceResult.Success(Unit), replacement)
        assertFalse(fileExists(path(photoB)))
        assertEquals(emptyList(), result.valueOrFail())
    }

    @Test
    fun checkPhotos_檔案不在而訂單仍引用_列為毀損() = runTest {
        // Given
        handle.create(ledger.location)
        val photoA = savePhoto("photo A")
        val photoB = savePhoto("photo B")
        save(makeOrder("A1").copy(photos = listOf(photoA)), makeOrder("A2").copy(photos = listOf(photoB)))
        val dataset = snapshot()

        // When
        val result = checksum.checkPhotos(dataset, PhotoCheck.SIZE) { checked ->
            if (checked == photoA) SystemFileSystem.delete(Path(path(photoB)))
        }

        // Then
        assertEquals(listOf(PersistenceFailure.PhotoCorruption("A2", photoB.sha256)), result.valueOrFail())
    }

    @Test
    fun checkPhotos_大小相符但內容不同_只有重新讀取內容時列為毀損() = runTest {
        // Given
        handle.create(ledger.location)
        val photo = savePhoto("photo A")
        save(makeOrder("A1").copy(photos = listOf(photo)))
        val dataset = snapshot()
        writeFile(path(photo), "photo B".encodeToByteArray())

        // When
        val bySize = checksum.checkPhotos(dataset, PhotoCheck.SIZE).valueOrFail()
        val byContent = checksum.checkPhotos(dataset, PhotoCheck.CONTENT).valueOrFail()

        // Then
        assertEquals(emptyList(), bySize)
        assertEquals(listOf(PersistenceFailure.PhotoCorruption("A1", photo.sha256)), byContent)
    }

    @Test
    fun checkPhotos_檢查途中資料庫關閉_回傳資料庫無法使用() = runTest {
        // Given
        handle.create(ledger.location)
        val photo = savePhoto("photo A")
        save(makeOrder("A1").copy(photos = listOf(photo)))
        val dataset = snapshot()
        SystemFileSystem.delete(Path(path(photo)))

        // When
        val result = checksum.checkPhotos(dataset, PhotoCheck.SIZE) { handle.close() }

        // Then
        assertEquals(PersistenceFailure.DatabaseUnavailable, result.failureOrFail())
    }

    @Test
    fun checkPhotos_檢查途中資料庫關閉再開啟_回傳資料庫無法使用() = runTest {
        // Given
        handle.create(ledger.location)
        val photo = savePhoto("photo A")
        save(makeOrder("A1").copy(photos = listOf(photo)))
        val dataset = snapshot()
        SystemFileSystem.delete(Path(path(photo)))
        var reopened: OpenDatabaseResult? = null

        // When
        val result = checksum.checkPhotos(dataset, PhotoCheck.SIZE) {
            handle.close()
            reopened = handle.openExisting(ledger.location)
        }

        // Then
        assertEquals(OpenDatabaseResult.Opened, reopened)
        assertEquals(PersistenceFailure.DatabaseUnavailable, result.failureOrFail())
    }

    @Test
    fun checkPhotos_檢查途中取消_不再檢查下一張() = runTest {
        // Given
        handle.create(ledger.location)
        val photoA = savePhoto("photo A")
        val photoB = savePhoto("photo B")
        save(makeOrder("A1").copy(photos = listOf(photoA)), makeOrder("A2").copy(photos = listOf(photoB)))
        val dataset = snapshot()
        val checkedPhotos = mutableListOf<PhotoRef>()

        // When
        val checking = launch {
            val job = currentCoroutineContext().job
            checksum.checkPhotos(dataset, PhotoCheck.SIZE) { checked ->
                checkedPhotos += checked
                job.cancel()
            }
        }
        checking.join()

        // Then
        assertTrue(checking.isCancelled)
        assertEquals(listOf(photoA), checkedPhotos)
    }

    // endregion

    private suspend fun snapshot(): LedgerDataset = checksum.readSnapshot().valueOrFail()

    private suspend fun save(vararg orders: LedgerOrder) {
        handle.write { database -> orders.forEach(OrderRecords(database)::insert) }.valueOrFail()
    }

    private fun savePhoto(content: String): PhotoRef {
        val bytes = content.encodeToByteArray()
        return PhotoRef(sha256(bytes), bytes.size.toLong()).also { writeFile(path(it), bytes) }
    }

    private fun path(photo: PhotoRef) = "${ledger.location.photosDirectory}/${photo.sha256}"
}
