@file:OptIn(LedgerLifecycleApi::class, ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.data.photo

import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.DriverFactory
import com.leoho.buyledger.shared.data.FailingQueryDriver
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.OpenDatabaseResult
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceFailureException
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.TemporaryLedger
import com.leoho.buyledger.shared.data.failureOrFail
import com.leoho.buyledger.shared.data.fileDriverFactory
import com.leoho.buyledger.shared.data.fileExists
import com.leoho.buyledger.shared.data.makeOrder
import com.leoho.buyledger.shared.data.readFile
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.data.sha256
import com.leoho.buyledger.shared.data.valueOrFail
import com.leoho.buyledger.shared.data.writeFile
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertTrue
import kotlin.time.Clock
import kotlin.time.Duration.Companion.days
import kotlin.time.Duration.Companion.hours
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.async
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem

/** 以真實檔案執行 */
class PhotoStorageTest {

    private val ledger = TemporaryLedger()
    private var now = Clock.System.now()
    private val clock = object : Clock {
        override fun now() = this@PhotoStorageTest.now
    }
    private val handle = DatabaseHandle(fileDriverFactory(), clock, Dispatchers.Default)
    private val store = PhotoStore(handle)

    private val photoA = "photo A".encodeToByteArray()
    private val photoB = "photo B, larger".encodeToByteArray()

    @AfterTest
    fun deleteFiles() {
        ledger.delete()
    }

    // region 寫入

    // spectra-scenario: shared-ledger-database / Two orders share a photo
    @Test
    fun write_兩筆訂單有相同的照片_只有一個檔案且都刪除後才消失() = runTest {
        // Given
        handle.create(ledger.location)

        // When
        save("A1", stage("1", photoA)).valueOrFail()
        save("A2", stage("2", photoA)).valueOrFail()
        val filesAfterSaving = photoFiles()
        remove("A1").valueOrFail()
        val filesAfterFirstRemoval = photoFiles()
        remove("A2").valueOrFail()

        // Then
        assertEquals(listOf(sha256(photoA)), filesAfterSaving)
        assertEquals(filesAfterSaving, filesAfterFirstRemoval)
        assertEquals(emptyList(), photoFiles())
        assertEquals(emptyList(), stagingFiles())
    }

    @Test
    fun write_沿用與新照片混合_依交出的順序保存() = runTest {
        // Given
        handle.create(ledger.location)
        save("A1", stage("1", photoA)).valueOrFail()

        // When
        save("A1", stage("2", photoB), PhotoInput.Stored(sha256(photoA)), stage("3", photoB)).valueOrFail()

        // Then
        val files = readPhotos("A1").valueOrFail()
        assertEquals(listOf(photoB, photoA, photoB).map(::sha256), files.map { it.sha256 })
        assertEquals(listOf(photoB, photoA, photoB).map { it.size.toLong() }, files.map { it.byteCount })
        assertEquals(listOf(photoB, photoA, photoB).map(::sha256), files.map { sha256(readFile(it.path)) })
        assertEquals(emptyList(), stagingFiles())
    }

    @Test
    fun write_訂單改用另一張照片_刪除原本的檔案() = runTest {
        // Given
        handle.create(ledger.location)
        save("A1", stage("1", photoA)).valueOrFail()

        // When
        save("A1", stage("2", photoB)).valueOrFail()

        // Then
        assertEquals(listOf(sha256(photoB)), photoFiles())
    }

    @Test
    fun write_寫入列失敗_暫存檔留在原處可以再試一次() = runTest {
        // Given
        handle.create(ledger.location)
        val inputs = arrayOf(stage("1", photoA), stage("2", photoA), stage("3", photoB))
        val failure = PersistenceFailure.DataCorruption("LedgerOrder", "A1", "chargedAmount")

        // When
        val failedResult = save("A1", *inputs, failure = failure)
        val filesAfterFailure = photoFiles()
        val stagingAfterFailure = stagingFiles()
        val retriedResult = save("A1", *inputs)

        // Then
        assertEquals(PersistenceResult.Failure(failure), failedResult)
        assertEquals(emptyList(), filesAfterFailure)
        assertEquals(listOf("1", "2", "3"), stagingAfterFailure)
        assertEquals(PersistenceResult.Success(Unit), retriedResult)
        assertEquals(3, readPhotos("A1").valueOrFail().size)
        assertEquals(emptyList(), stagingFiles())
    }

    @Test
    fun write_換照片時寫入列失敗_原本的照片仍在() = runTest {
        // Given
        handle.create(ledger.location)
        save("A1", stage("1", photoA)).valueOrFail()

        // When
        save("A1", stage("2", photoB), failure = PersistenceFailure.DatabaseUnavailable).failureOrFail()

        // Then
        assertEquals(listOf(sha256(photoA)), readPhotos("A1").valueOrFail().map { it.sha256 })
        assertEquals(listOf(sha256(photoA)), photoFiles())
    }

    @Test
    fun write_暫存檔不存在_失敗且先放好的檔案也復原() = runTest {
        // Given
        handle.create(ledger.location)
        val missing = PhotoInput.Staged("${ledger.location.photoStagingDirectory}/missing")

        // When
        val failure = save("A1", stage("1", photoA), missing).failureOrFail()

        // Then
        assertTrue(failure is PersistenceFailure.SaveFailed, "$failure")
        assertEquals(emptyList(), photoFiles())
        assertEquals(listOf("1"), stagingFiles())
        assertEquals(emptyList(), orderIds())
    }

    // spectra-scenario: shared-ledger-database / A stored photo is handed over as a staging file
    @Test
    fun write_交出的暫存檔其實是已保存的照片_失敗且照片仍在() = runTest {
        // Given
        handle.create(ledger.location)
        save("A1", stage("1", photoA)).valueOrFail()
        val stored = PhotoInput.Staged(photoPath(photoA))

        // When
        val failures = listOf(
            save("A2", stage("2", photoB), stored),
            store.adopt(stored.path, verifiesExisting = false),
            store.restore(sha256(photoA), stored.path),
        ).map { it.failureOrFail() }

        // Then
        assertTrue(failures.all { it is PersistenceFailure.SaveFailed }, "$failures")
        assertEquals(listOf("A1"), orderIds())
        assertEquals(listOf(sha256(photoA)), photoFiles())
        assertEquals(listOf("2"), stagingFiles())
    }

    // spectra-scenario: shared-ledger-database / A stored photo is handed over as a staging file
    @Test
    fun write_第二張的暫存檔不在暫存目錄_第一張還沒搬動就失敗() = runTest {
        // Given：第一張照片已有大小不符的檔案，搬動時會被取代
        val damaged = byteArrayOf(0)
        handle.create(ledger.location)
        save("A1", stage("1", photoA)).valueOrFail()
        writeFile(photoPath(photoB), damaged)

        // When
        val failure = save("A2", stage("2", photoB), PhotoInput.Staged(photoPath(photoA))).failureOrFail()

        // Then
        assertIs<PersistenceFailure.SaveFailed>(failure)
        assertContentEquals(damaged, readFile(photoPath(photoB)))
        assertEquals(listOf("2"), stagingFiles())
    }

    /** 平台自己組出的暫存檔路徑只有一個 `/`，和照片目錄怎麼寫無關 */
    @Test
    fun write_照片目錄以斜線結尾_仍然認得暫存檔() = runTest {
        // Given
        handle.create(ledger.location.copy(photosDirectory = "${ledger.location.photosDirectory}/"))

        // When
        val result = save("A1", stage("1", photoA))

        // Then
        assertEquals(PersistenceResult.Success(Unit), result)
        assertEquals(listOf(sha256(photoA)), photoFiles())
    }

    // spectra-scenario: shared-ledger-database / Checking references fails after the commit
    @Test
    fun write_提交後查不到照片的引用_仍然成功並留下檔案() = runTest {
        // Given
        lateinit var driver: FailingQueryDriver
        val factory = object : DriverFactory() {
            private val base = fileDriverFactory()

            override fun readSchemaVersion(location: LedgerStorageLocation) = base.readSchemaVersion(location)

            override fun open(location: LedgerStorageLocation) = FailingQueryDriver(base.open(location)).also { driver = it }
        }
        val handle = DatabaseHandle(factory, clock, Dispatchers.Default)
        handle.create(ledger.location)
        save("A1", stage("1", photoA), on = handle).valueOrFail()

        // When
        driver.failingSql = "SELECT count(*) FROM OrderPhoto"
        val result = save("A1", stage("2", photoB), on = handle)

        // Then
        assertEquals(PersistenceResult.Success(Unit), result)
        assertEquals(1, driver.failureCount)
        assertEquals(listOf(sha256(photoB)), readPhotos("A1", on = handle).valueOrFail().map { it.sha256 })
        assertEquals(listOf(photoA, photoB).map(::sha256).sorted(), photoFiles())
        handle.close()
    }

    // endregion

    // region 引用

    // spectra-scenario: shared-ledger-database / Another transaction reuses a photo that lost its last reference
    @Test
    fun write_移除最後一個引用時另一筆訂單交出相同的照片_檔案仍在() = runTest {
        // Given
        val handle = DatabaseHandle(fileDriverFactory(), clock, StandardTestDispatcher(testScheduler))
        handle.create(ledger.location)
        save("A1", stage("1", photoA), on = handle).valueOrFail()
        val newPhoto = stage("2", photoA)

        // When：第二個寫入在第一個還沒結束時就開始等待
        val removal = async { remove("A1", on = handle) }
        val saving = async { save("A2", newPhoto, on = handle) }

        // Then
        removal.await().valueOrFail()
        saving.await().valueOrFail()
        assertEquals(listOf(sha256(photoA)), readPhotos("A2", on = handle).valueOrFail().map { it.sha256 })
        handle.close()
    }

    @Test
    fun write_移除引用前另一筆訂單已經沿用照片_檔案仍在() = runTest {
        // Given
        handle.create(ledger.location)
        save("A1", stage("1", photoA)).valueOrFail()

        // When
        save("A2", PhotoInput.Stored(sha256(photoA))).valueOrFail()
        remove("A1").valueOrFail()

        // Then
        assertEquals(listOf(sha256(photoA)), readPhotos("A2").valueOrFail().map { it.sha256 })
    }

    @Test
    fun write_沿用的照片檔已經不在_失敗且沒有寫入任何列() = runTest {
        // Given
        handle.create(ledger.location)
        save("A1", stage("1", photoA)).valueOrFail()
        deletePhoto(photoA)

        // When
        val failure = save("A2", stage("2", photoB), PhotoInput.Stored(sha256(photoA))).failureOrFail()

        // Then
        assertEquals(PersistenceFailure.PhotoCorruption("A2", sha256(photoA)), failure)
        assertEquals(listOf("A1"), orderIds())
        assertEquals(listOf("2"), stagingFiles())
    }

    @Test
    fun write_刪除的訂單照片檔已經不在_成功() = runTest {
        // Given
        handle.create(ledger.location)
        save("A1", stage("1", photoA)).valueOrFail()
        deletePhoto(photoA)

        // When
        val result = remove("A1")

        // Then
        assertEquals(PersistenceResult.Success(Unit), result)
        assertEquals(emptyList(), orderIds())
    }

    @Test
    fun write_資料庫中的雜湊不是雜湊格式_不動其他檔案() = runTest {
        // Given：雜湊是暫存目錄的名稱，直接當成路徑會刪到整個目錄
        handle.create(ledger.location)
        val directoryName = Path(ledger.location.photoStagingDirectory).name
        handle.write { database ->
            OrderRecords(database).insert(makeOrder("A1").copy(photos = listOf(PhotoRef(directoryName, 0))))
        }.valueOrFail()

        // When
        val readFailure = readPhotos("A1").failureOrFail()
        remove("A1").valueOrFail()

        // Then
        assertEquals(PersistenceFailure.PhotoCorruption("A1", directoryName), readFailure)
        assertTrue(fileExists(ledger.location.photoStagingDirectory))
    }

    // endregion

    // region 讀取

    // spectra-scenario: shared-ledger-database / One of two photo files was deleted
    @Test
    fun files_其中一張照片檔被刪除_回傳帶編號與雜湊的失敗() = runTest {
        // Given
        handle.create(ledger.location)
        save("A1", stage("1", photoA), stage("2", photoB)).valueOrFail()
        deletePhoto(photoB)

        // When
        val result = readPhotos("A1")

        // Then
        assertEquals(PersistenceFailure.PhotoCorruption("A1", sha256(photoB)), result.failureOrFail())
    }

    @Test
    fun files_照片檔的大小不符_回傳帶編號與雜湊的失敗() = runTest {
        // Given
        handle.create(ledger.location)
        save("A1", stage("1", photoA)).valueOrFail()
        writeFile(photoPath(photoA), photoA.copyOf(photoA.size - 1))

        // When
        val result = readPhotos("A1")

        // Then
        assertEquals(PersistenceFailure.PhotoCorruption("A1", sha256(photoA)), result.failureOrFail())
    }

    // endregion

    // region 直接處理檔案

    @Test
    fun adopt_檔案比讀取的緩衝區大_雜湊與大小正確() = runTest {
        // Given
        handle.create(ledger.location)
        val photo = ByteArray(200_001) { (it * 31).toByte() }
        val staged = stage("1", photo)

        // When
        val result = store.adopt(staged.path, verifiesExisting = false)

        // Then
        assertEquals(PersistenceResult.Success(PhotoRef(sha256(photo), 200_001)), result)
        assertTrue(photo.contentEquals(readFile(photoPath(photo))))
        assertEquals(emptyList(), stagingFiles())
    }

    @Test
    fun adopt_既有檔案的大小不符_以暫存檔取代() = runTest {
        // Given
        handle.create(ledger.location)
        writeFile(photoPath(photoA), photoA.copyOf(3))

        // When
        store.adopt(stage("1", photoA).path, verifiesExisting = false).valueOrFail()

        // Then
        assertTrue(photoA.contentEquals(readFile(photoPath(photoA))))
        assertEquals(emptyList(), stagingFiles())
    }

    // spectra-scenario: shared-ledger-database / A damaged file is replaced during a verified adoption
    @Test
    fun adopt_既有檔案的大小相同但內容不同_要求驗證時才取代() = runTest {
        // Given
        handle.create(ledger.location)
        val damaged = ByteArray(photoA.size)
        writeFile(photoPath(photoA), damaged)

        // When
        store.adopt(stage("1", photoA).path, verifiesExisting = false).valueOrFail()
        val contentWithoutVerifying = readFile(photoPath(photoA))
        store.adopt(stage("2", photoA).path, verifiesExisting = true).valueOrFail()

        // Then
        assertTrue(damaged.contentEquals(contentWithoutVerifying))
        assertTrue(photoA.contentEquals(readFile(photoPath(photoA))))
        assertEquals(emptyList(), stagingFiles())
    }

    // spectra-scenario: shared-ledger-database / Restoring a missing photo file
    @Test
    fun restore_照片檔遺失_只接受內容相符的檔案() = runTest {
        // Given
        handle.create(ledger.location)
        save("A1", stage("1", photoA)).valueOrFail()
        deletePhoto(photoA)

        // When
        val restored = store.restore(sha256(photoA), stage("2", photoA).path)
        val photosAfterRestoring = readPhotos("A1")
        val rejected = store.restore(sha256(photoA), stage("3", photoB).path)

        // Then
        assertEquals(PersistenceResult.Success(Unit), restored)
        assertEquals(listOf(sha256(photoA)), photosAfterRestoring.valueOrFail().map { it.sha256 })
        assertEquals(PersistenceFailure.PhotoContentMismatch(sha256(photoA)), rejected.failureOrFail())
        assertTrue(photoA.contentEquals(readFile(photoPath(photoA))))
        assertEquals(listOf("3"), stagingFiles())
    }

    // endregion

    // region 清理

    // spectra-scenario: shared-ledger-database / Interruption between the file and the rows
    @Test
    fun cleanUpPhotos_沒有訂單使用的檔案放了8天_清掉且保留使用中的照片() = runTest {
        // Given
        handle.create(ledger.location)
        save("A1", stage("1", photoA)).valueOrFail()
        store.adopt(stage("2", photoB).path, verifiesExisting = false).valueOrFail()
        stage("3", photoB)
        writeFile("${ledger.location.photosDirectory}/other.txt", photoB)
        now += 8.days

        // When
        val result = handle.cleanUpPhotos()

        // Then
        assertEquals(PersistenceResult.Success(Unit), result)
        assertEquals(listOf(sha256(photoA), "other.txt").sorted(), photoFiles())
        assertEquals(emptyList(), stagingFiles())
        assertEquals(1, readPhotos("A1").valueOrFail().size)
    }

    @Test
    fun cleanUpPhotos_還沒超過保留的時間_不清理() = runTest {
        // Given
        handle.create(ledger.location)
        store.adopt(stage("1", photoA).path, verifiesExisting = false).valueOrFail()
        stage("2", photoB)

        // When
        now += 23.hours
        handle.cleanUpPhotos().valueOrFail()
        val stagingFilesBeforeOneDay = stagingFiles()
        now += 6.days
        handle.cleanUpPhotos().valueOrFail()

        // Then
        assertEquals(listOf("2"), stagingFilesBeforeOneDay)
        assertEquals(emptyList(), stagingFiles())
        assertEquals(listOf(sha256(photoA)), photoFiles())
    }

    // spectra-scenario: shared-ledger-database / Interruption between the file and the rows
    /** 匯入中斷後重新開啟時，已放好的照片要留給下一次匯入沿用 */
    @Test
    fun openExisting_沒有訂單使用的檔案放了8天_不清理() = runTest {
        // Given
        handle.create(ledger.location)
        store.adopt(stage("1", photoA).path, verifiesExisting = false).valueOrFail()
        stage("2", photoB)
        handle.close()
        now += 8.days

        // When
        handle.openExisting(ledger.location)

        // Then
        assertEquals(listOf(sha256(photoA)), photoFiles())
        assertEquals(listOf("2"), stagingFiles())
    }

    /** 備份可能不含照片目錄，還原後平台要有地方放暫存檔 */
    @Test
    fun openExisting_照片目錄不在_重新建立暫存目錄() = runTest {
        // Given
        handle.create(ledger.location)
        handle.close()
        SystemFileSystem.delete(Path(ledger.location.photoStagingDirectory))
        SystemFileSystem.delete(Path(ledger.location.photosDirectory))

        // When
        val result = handle.openExisting(ledger.location)

        // Then
        assertEquals(OpenDatabaseResult.Opened, result)
        assertTrue(fileExists(ledger.location.photoStagingDirectory))
    }

    // spectra-scenario: shared-ledger-database / Cleanup does not race a write
    @Test
    fun cleanUpPhotos_寫入放好照片但還沒提交_等寫入完成才清理() = runTest {
        // Given
        val handle = DatabaseHandle(fileDriverFactory(), clock, StandardTestDispatcher(testScheduler))
        handle.create(ledger.location)
        val staged = stage("1", photoA)
        val canContinue = CompletableDeferred<Unit>()
        val saving = async {
            handle.writePhotos { database, photos ->
                val photo = photos.adopt(staged, verifiesExisting = false)
                canContinue.await()
                database.transaction { OrderRecords(database).insert(makeOrder("A1").copy(photos = listOf(photo))) }
            }
        }
        runCurrent()
        now += 8.days

        // When
        val cleaning = async { handle.cleanUpPhotos() }
        runCurrent()
        val isCleanedEarly = cleaning.isCompleted
        canContinue.complete(Unit)

        // Then
        saving.await().valueOrFail()
        assertFalse(isCleanedEarly)
        assertEquals(PersistenceResult.Success(Unit), cleaning.await())
        assertEquals(listOf(sha256(photoA)), readPhotos("A1", on = handle).valueOrFail().map { it.sha256 })
        handle.close()
    }

    // endregion

    /** 平台寫好的暫存檔 */
    private fun stage(name: String, bytes: ByteArray): PhotoInput.Staged {
        val path = "${ledger.location.photoStagingDirectory}/$name"
        writeFile(path, bytes)
        return PhotoInput.Staged(path)
    }

    /** 以指定的照片保存訂單；有 [failure] 時在寫入列之後失敗 */
    private suspend fun save(
        id: String,
        vararg inputs: PhotoInput,
        failure: PersistenceFailure? = null,
        on: DatabaseHandle = handle,
    ): PersistenceResult<Unit> = on.writePhotos { database, photos ->
        photos.write(mapOf(id to inputs.toList())) { photosByOrder ->
            val records = OrderRecords(database)
            records.delete(id)
            records.insert(makeOrder(id).copy(photos = photosByOrder.getValue(id)))
            failure?.let { throw PersistenceFailureException(it) }
        }
    }

    private suspend fun remove(id: String, on: DatabaseHandle = handle): PersistenceResult<Unit> =
        on.writePhotos { database, photos ->
            photos.write(mapOf(id to emptyList())) { OrderRecords(database).delete(id) }
        }

    private suspend fun readPhotos(id: String, on: DatabaseHandle = handle): PersistenceResult<List<PhotoFile>> =
        on.readPhotos { database, photos -> photos.files(id, OrderRecords(database).fetchPhotos(id)) }

    private suspend fun orderIds(): List<String> =
        handle.read { database -> OrderRecords(database).fetchAll().map { it.id } }.valueOrFail()

    private fun photoPath(photo: ByteArray) = "${ledger.location.photosDirectory}/${sha256(photo)}"

    private fun deletePhoto(photo: ByteArray) {
        SystemFileSystem.delete(Path(photoPath(photo)))
    }

    /** 照片目錄中的檔案，不含暫存目錄 */
    private fun photoFiles(): List<String> = fileNames(ledger.location.photosDirectory)

    private fun stagingFiles(): List<String> = fileNames(ledger.location.photoStagingDirectory)

    private fun fileNames(directory: String): List<String> = SystemFileSystem.list(Path(directory))
        .filter { SystemFileSystem.metadataOrNull(it)?.isRegularFile == true }
        .map { it.name }
        .sorted()
}
