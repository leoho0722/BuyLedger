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
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.async
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertTrue
import kotlin.time.Clock
import kotlin.time.Duration.Companion.days
import kotlin.time.Duration.Companion.hours

/** 以真實檔案執行 */
class PhotoStorageTest {

    /** 每個測試各自的暫存帳本，[deleteFiles] 會刪除它 */
    private val ledger = TemporaryLedger()

    /** 測試的現在時間，[clock] 回傳它，測試可以往後推以模擬時間經過 */
    private var now = Clock.System.now()

    /** 回傳 [now] 的時鐘，[handle] 用它判斷照片的保留期限 */
    private val clock = object : Clock {
        override fun now() = this@PhotoStorageTest.now
    }

    /** 以真實檔案開啟的 [DatabaseHandle]，時間用 [clock] */
    private val handle = DatabaseHandle(fileDriverFactory(), clock, Dispatchers.Default)

    /** 直接處理照片檔的 [PhotoStore] */
    private val store = PhotoStore(handle)

    /** 第一張測試照片的內容 */
    private val photoA = "photo A".encodeToByteArray()

    /** 第二張測試照片的內容，比 [photoA] 大 */
    private val photoB = "photo B, larger".encodeToByteArray()

    /** 刪除測試產生的暫存帳本 */
    @AfterTest
    fun deleteFiles() {
        ledger.delete()
    }

    // region 寫入

    // spectra-scenario: shared-ledger-database / Two orders share a photo
    /** 驗證兩筆訂單有相同的照片時只保存一個檔案，兩筆都刪除後檔案才消失 */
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

    /** 驗證沿用的照片與新照片混在一起時，依交出的順序保存 */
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

    /** 驗證訂單改用另一張照片時，刪除原本的照片檔 */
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

    /** 驗證寫入列失敗時不留下照片檔，暫存檔留在原處，同樣的輸入可以再試一次 */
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

    /** 驗證換照片時寫入列失敗，原本的照片仍在 */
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

    /** 驗證暫存檔不存在時寫入失敗，先放進照片目錄的檔案也會復原 */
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

    /** 驗證只有還在暫存目錄的檔案才算暫存照片還在，已被系統清掉或放在其他位置的都不算 */
    @Test
    fun exists_暫存目錄的檔案_只有還在的才成立() = runTest {
        // Given
        handle.create(ledger.location)
        save("A1", stage("1", photoA)).valueOrFail()
        val staged = stage("2", photoB)
        val stagedPhotos = makeStagedPhotos(ledger.location, Dispatchers.Default)

        // When / Then
        assertTrue(stagedPhotos.exists(staged.path))
        assertFalse(stagedPhotos.exists("${ledger.location.photoStagingDirectory}/1"))
        assertFalse(stagedPhotos.exists(photoPath(photoA)))
    }

    /** 驗證只刪除指定的暫存檔，已經不在的不算失敗 */
    @Test
    fun discard_暫存目錄的檔案_只刪除指定的() = runTest {
        // Given
        handle.create(ledger.location)
        val discarded = stage("1", photoA)
        stage("2", photoB)
        val missing = "${ledger.location.photoStagingDirectory}/missing"

        // When
        makeStagedPhotos(ledger.location, Dispatchers.Default).discard(listOf(missing, discarded.path))

        // Then
        assertEquals(listOf("2"), stagingFiles())
    }

    /** 驗證要刪除的檔案有一個是已保存的照片時丟出例外，任何檔案都沒有刪除 */
    @Test
    fun discard_其中一個不在暫存目錄_沒有刪除任何檔案() = runTest {
        // Given
        handle.create(ledger.location)
        save("A1", stage("1", photoA)).valueOrFail()
        val staged = stage("2", photoB)
        val stagedPhotos = makeStagedPhotos(ledger.location, Dispatchers.Default)

        // When
        assertFailsWith<IllegalArgumentException> { stagedPhotos.discard(listOf(staged.path, photoPath(photoA))) }

        // Then
        assertEquals(listOf("2"), stagingFiles())
        assertEquals(listOf(sha256(photoA)), photoFiles())
    }

    // spectra-scenario: shared-ledger-database / A stored photo is handed over as a staging file
    /** 驗證交出照片目錄裡的檔案當作暫存檔時，寫入、匯入與補回都失敗，照片仍在 */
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
    /** 驗證第二張暫存檔不在暫存目錄時，第一張還沒搬動就失敗 */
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

    /** 驗證照片目錄的路徑以 `/` 結尾時，仍然認得暫存檔；平台自己組出的暫存檔路徑只有一個 `/`，和照片目錄怎麼寫無關 */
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
    /** 驗證提交後查不到照片的引用時，寫入仍然成功，照片檔都留下 */
    @Test
    fun write_提交後查不到照片的引用_仍然成功並留下檔案() = runTest {
        // Given
        lateinit var driver: FailingQueryDriver
        val factory = object : DriverFactory() {
            private val base = fileDriverFactory()

            override fun readSchemaVersion(location: LedgerStorageLocation) = base.readSchemaVersion(location)

            override fun open(location: LedgerStorageLocation) =
                FailingQueryDriver(base.open(location)).also { driver = it }

            override fun indicatesDamage(error: Throwable) = base.indicatesDamage(error)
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
    /** 驗證移除最後一個引用時，另一筆訂單同時交出相同的照片，檔案仍在 */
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

    /** 驗證移除引用前，另一筆訂單已經沿用照片，檔案仍在 */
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

    /** 驗證沿用的照片沒有任何訂單引用、檔案也不在時，寫入失敗且沒有寫入任何列 */
    @Test
    fun write_沿用的照片沒有訂單引用而且檔案不在_失敗且沒有寫入任何列() = runTest {
        // Given
        handle.create(ledger.location)
        save("A1").valueOrFail()

        // When
        val failure = save("A2", stage("2", photoB), PhotoInput.Stored(sha256(photoA))).failureOrFail()

        // Then
        assertEquals(PersistenceFailure.PhotoCorruption("A2", sha256(photoA)), failure)
        assertEquals(listOf("A1"), orderIds())
        assertEquals(listOf("2"), stagingFiles())
    }

    /** 驗證訂單的照片檔已經不在時，刪除訂單仍然成功 */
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

    /** 驗證資料庫中的雜湊不是雜湊格式時，讀取回報毀損，刪除訂單時不動暫存目錄 */
    @Test
    fun write_資料庫中的雜湊不是雜湊格式_不動其他檔案() = runTest {
        // Given：雜湊是暫存目錄的名稱，直接當成路徑會刪到整個目錄
        handle.create(ledger.location)
        val directoryName = Path(ledger.location.photoStagingDirectory).name
        handle
            .write { database ->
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

    /** 驗證其中一張照片檔被刪除時，回傳帶有訂單編號與雜湊的 [PersistenceFailure.PhotoCorruption] */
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

    /** 驗證照片檔的大小不符時，回傳帶有訂單編號與雜湊的 [PersistenceFailure.PhotoCorruption] */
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

    /** 驗證檔案比讀取的緩衝區大時，雜湊與大小仍然正確 */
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

    /** 驗證既有檔案的大小不符時，以暫存檔取代它 */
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
    /** 驗證既有檔案大小相同但內容不同時，只有要求驗證的匯入會以暫存檔取代 */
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
    /** 驗證照片檔遺失時，只接受內容相符的暫存檔補回 */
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
    /** 驗證放了 8 天、沒有訂單使用的照片檔與暫存檔會被清掉，使用中的照片與非雜湊格式的檔案保留 */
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

    /** 驗證未超過保留時間的檔案不清理，暫存檔一天內保留，沒有訂單使用的照片檔七天內保留 */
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
    /** 驗證重新開啟不會清理沒有訂單使用的檔案；匯入中斷後，已放好的照片要留給下一次匯入沿用 */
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

    /** 驗證照片目錄不在時，開啟會重新建立暫存目錄；備份可能不含照片目錄，還原後平台要有地方放暫存檔 */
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
    /** 驗證照片已放好但列還沒提交時，清理要等寫入完成，照片仍保留 */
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

    /**
     * 模擬平台寫好的暫存檔
     *
     * @param name 暫存檔的名稱，直接放在暫存目錄下
     * @param bytes 照片的內容
     * @return 指向這個暫存檔的 [PhotoInput.Staged]
     */
    private fun stage(name: String, bytes: ByteArray): PhotoInput.Staged {
        val path = "${ledger.location.photoStagingDirectory}/$name"
        writeFile(path, bytes)
        return PhotoInput.Staged(path)
    }

    /**
     * 以指定的照片保存訂單
     *
     * @param id 訂單編號
     * @param inputs 訂單的照片，依給定的順序保存
     * @param failure 寫入列之後丟出的失敗，`null` 時不失敗
     * @param on 寫入的連線，預設是 [handle]
     * @return 寫入的 [PersistenceResult]
     */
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

    /**
     * 刪除訂單，並移除它對照片的引用
     *
     * @param id 訂單編號
     * @param on 寫入的連線，預設是 [handle]
     * @return 刪除的 [PersistenceResult]
     */
    private suspend fun remove(id: String, on: DatabaseHandle = handle): PersistenceResult<Unit> =
        on.writePhotos { database, photos ->
            photos.write(mapOf(id to emptyList())) { OrderRecords(database).delete(id) }
        }

    /**
     * 讀出訂單的照片檔，任何一張的檔案不在或大小不符時是失敗
     *
     * @param id 訂單編號
     * @param on 讀取的連線，預設是 [handle]
     * @return 照片檔的 [PersistenceResult]，成功時依訂單中照片的順序
     */
    private suspend fun readPhotos(id: String, on: DatabaseHandle = handle): PersistenceResult<List<PhotoFile>> =
        on.readPhotos { database, photos -> photos.files(id, OrderRecords(database).fetchPhotos(id)) }

    /**
     * 讀出資料庫中所有訂單的編號，讀取失敗時測試失敗
     *
     * @return 訂單編號，依訂單日期由新到舊，日期相同時依編號
     */
    private suspend fun orderIds(): List<String> =
        handle.read { database -> OrderRecords(database).fetchAll().map { it.id } }.valueOrFail()

    /**
     * 取得照片檔的路徑
     *
     * @param photo 照片的內容
     * @return 照片目錄底下、檔名是內容雜湊的路徑
     */
    private fun photoPath(photo: ByteArray) = "${ledger.location.photosDirectory}/${sha256(photo)}"

    /**
     * 刪除照片目錄中這張照片的檔案
     *
     * @param photo 照片的內容
     */
    private fun deletePhoto(photo: ByteArray) {
        SystemFileSystem.delete(Path(photoPath(photo)))
    }

    /**
     * 列出照片目錄中的檔案
     *
     * @return 檔案名稱，依名稱排序；不含暫存目錄
     */
    private fun photoFiles(): List<String> = fileNames(ledger.location.photosDirectory)

    /**
     * 列出暫存目錄中的檔案
     *
     * @return 檔案名稱，依名稱排序
     */
    private fun stagingFiles(): List<String> = fileNames(ledger.location.photoStagingDirectory)

    /**
     * 列出目錄中一般檔案的名稱，子目錄不列入
     *
     * @param directory 要列出的目錄
     * @return 檔案名稱，依名稱排序
     */
    private fun fileNames(directory: String): List<String> = SystemFileSystem
        .list(Path(directory))
        .filter { SystemFileSystem.metadataOrNull(it)?.isRegularFile == true }
        .map { it.name }
        .sorted()
}
