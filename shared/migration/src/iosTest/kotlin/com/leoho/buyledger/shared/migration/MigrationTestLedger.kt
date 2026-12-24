@file:OptIn(ExperimentalForeignApi::class, ExperimentalUuidApi::class)

package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerRecordCounts
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.MigrationStateRepository
import com.leoho.buyledger.shared.data.NativeDriverFactory
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.checksum.DatasetReport
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.time.Clock
import kotlin.time.Duration.Companion.days
import kotlin.time.Instant
import kotlin.uuid.ExperimentalUuidApi
import kotlin.uuid.Uuid
import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.coroutines.Dispatchers
import kotlinx.io.buffered
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem
import kotlinx.io.files.SystemTemporaryDirectory
import kotlinx.io.readByteArray
import platform.Foundation.NSDate
import platform.Foundation.NSFileManager
import platform.Foundation.NSFileModificationDate
import platform.Foundation.dateWithTimeIntervalSince1970
import platform.Foundation.timeIntervalSince1970

/** 每個測試各自的暫存目錄，目錄的配置和 App 相同：照片在資料庫的目錄裡 */
internal class MigrationTestLedger {

    val root = Path(SystemTemporaryDirectory, "migration-${Uuid.random()}").toString()

    val location = LedgerStorageLocation("$root/BuyLedger-shared", "$root/BuyLedger-shared/OrderPhotos")

    /** 測試中的「現在」；檔案的修改時間由系統決定，所以用真實的時間 */
    val now: Instant = Instant.fromEpochMilliseconds(Clock.System.now().toEpochMilliseconds())

    val clock = object : Clock {
        override fun now() = this@MigrationTestLedger.now
    }

    val handle = makeHandle()
    val state = MigrationStateRepository(handle)
    val reset = makeLedgerReset(handle, location, clock, ::makeHandle)
    val ledger = makeMigrationLedger(handle, location, clock)

    fun makeHandle() = DatabaseHandle(NativeDriverFactory(), clock, Dispatchers.Default)

    fun makeSession() = makeLegacyImportSession(handle, location, reset, clock)

    /** 以 [readBack] 代替寫入之後的讀取 */
    fun makeSession(readBack: suspend () -> PersistenceResult<DatasetReport>) =
        LegacyImportSession(handle, location, reset, clock, readBack)

    /** 目前的狀態；讀不到時測試失敗 */
    suspend fun status(): MigrationLedgerStatus = assertNotNull(ledger.status())

    /** 寫一個照片暫存檔，回傳路徑 */
    fun stagePhoto(content: String): String =
        "${location.photoStagingDirectory}/${Uuid.random()}".also { writeFile(it, content) }

    /** 照片目錄裡的檔名，不含暫存目錄 */
    fun storedPhotoNames(): Set<String> = storedPhotoNames(location)

    /** 關閉資料庫並刪除暫存目錄 */
    suspend fun delete() {
        handle.close()
        NSFileManager.defaultManager.removeItemAtPath(root, error = null)
    }
}

/** 在暫存目錄執行 [block]，結束後刪除 */
internal suspend fun withTestLedger(block: suspend MigrationTestLedger.() -> Unit) {
    val ledger = MigrationTestLedger()
    try {
        ledger.block()
    } finally {
        ledger.delete()
    }
}

/** [location] 的照片目錄裡的檔名，不含暫存目錄 */
internal fun storedPhotoNames(location: LedgerStorageLocation): Set<String> =
    SystemFileSystem.list(Path(location.photosDirectory))
        .filter { SystemFileSystem.metadataOrNull(it)?.isRegularFile == true }
        .map { it.name }
        .toSet()

/** 沒有任何紀錄的筆數 */
internal val emptyCounts = LedgerRecordCounts(0, 0, 0, 0, 0, 0, 0, 0)

/** 剛建立的共用資料庫的狀態 */
internal val emptyStatus = MigrationLedgerStatus(
    importCompletedAtEpochMillis = null,
    importLastOutcome = null,
    importConsecutiveFailures = 0,
    primarySwitchedAtEpochMillis = null,
    landedAtEpochMillis = null,
    recordCounts = emptyCounts,
    issues = emptyList(),
    shadow = ShadowStatistics(null, 0, 0, 0, 0, null, null),
    isRebuildPending = false,
    formula = FormulaCheckStatistics(0, 0, null),
    landing = LandingProgress(0, null, stop = null),
    lastAlignment = null,
    alignmentBackupName = null,
    orderIdsMissingPhotos = emptyList(),
)

internal fun writeFile(path: String, content: String) {
    Path(path).parent?.let(SystemFileSystem::createDirectories)
    SystemFileSystem.sink(Path(path)).buffered().use { it.write(content.encodeToByteArray()) }
}

internal fun readFile(path: String): String =
    SystemFileSystem.source(Path(path)).buffered().use { it.readByteArray() }.decodeToString()

internal fun deleteFile(path: String) = SystemFileSystem.delete(Path(path))

internal fun fileExists(path: String): Boolean = SystemFileSystem.exists(Path(path))

/** 把檔案的修改時間設為 [days] 天前，回傳設定的時間 (epoch 秒) */
internal fun ageFile(path: String, days: Int): Double {
    val time = (Clock.System.now() - days.days).epochSeconds.toDouble()
    val attributes = mapOf<Any?, Any?>(NSFileModificationDate to NSDate.dateWithTimeIntervalSince1970(time))
    NSFileManager.defaultManager.setAttributes(attributes, ofItemAtPath = path, error = null)
    assertEquals(time, modificationTime(path))
    return time
}

/** 檔案的修改時間 (epoch 秒) */
internal fun modificationTime(path: String): Double? =
    (NSFileManager.defaultManager.attributesOfItemAtPath(path, error = null)?.get(NSFileModificationDate) as? NSDate)
        ?.timeIntervalSince1970

/** 取出成功的內容；失敗時測試失敗並顯示原因 */
internal fun <T> PersistenceResult<T>.valueOrFail(): T = assertIs<PersistenceResult.Success<T>>(this, "$this").value
