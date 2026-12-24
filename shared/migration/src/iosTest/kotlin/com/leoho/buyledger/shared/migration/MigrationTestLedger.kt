@file:OptIn(ExperimentalForeignApi::class, ExperimentalUuidApi::class)

package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerRecordCounts
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.MigrationStateRepository
import com.leoho.buyledger.shared.data.NativeDriverFactory
import com.leoho.buyledger.shared.data.OrderRepository
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.WriteBackPolicy
import com.leoho.buyledger.shared.data.checksum.DatasetReport
import com.leoho.buyledger.shared.data.makeLedgerWriter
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

    /** 這次測試專用的暫存目錄，名稱含隨機的 UUID */
    val root = Path(SystemTemporaryDirectory, "migration-${Uuid.random()}").toString()

    /** 測試用的共用資料庫與照片位置，都在 [root] 底下 */
    val location = LedgerStorageLocation("$root/BuyLedger-shared", "$root/BuyLedger-shared/OrderPhotos")

    /** 測試中的「現在」；檔案的修改時間由系統決定，所以用真實的時間 */
    val now: Instant = Instant.fromEpochMilliseconds(Clock.System.now().toEpochMilliseconds())

    /** 固定回傳 [now] 的時鐘 */
    val clock = object : Clock {
        override fun now() = this@MigrationTestLedger.now
    }

    /** 測試用的共用資料庫連線 */
    val handle = makeHandle()

    /** 使用 [handle] 的遷移狀態讀寫 */
    val state = MigrationStateRepository(handle)

    /** 使用 [handle] 的訂單讀寫，不需要寫回 */
    val orders = OrderRepository(handle, makeLedgerWriter(handle, WriteBackPolicy.NOT_USED, Dispatchers.Default))

    /** 清空與移開共用資料庫的 [LedgerReset] */
    val reset = makeLedgerReset(handle, location, clock, ::makeHandle)

    /** 被測試的 [MigrationLedger] */
    val ledger = makeMigrationLedger(handle, location, clock)

    /**
     * 建立新的資料庫連線，讀寫在 `Dispatchers.Default` 上執行
     *
     * @return 還沒開啟的連線
     */
    fun makeHandle() = DatabaseHandle(NativeDriverFactory(), clock, Dispatchers.Default)

    /**
     * 建立使用預設讀回方式的匯入
     *
     * @return 還沒開始的 [LegacyImportSession]
     */
    fun makeSession() = makeLegacyImportSession(handle, location, reset, clock)

    /**
     * 以 [readBack] 代替寫入之後的讀取
     *
     * @param readBack 寫入之後讀回帳本並計算 checksum 的函式
     * @return 還沒開始的 [LegacyImportSession]
     */
    fun makeSession(readBack: suspend () -> PersistenceResult<DatasetReport>) =
        LegacyImportSession(handle, location, reset, clock, readBack)

    /**
     * 目前的狀態；讀不到時測試失敗
     *
     * @return 目前的遷移狀態
     */
    suspend fun status(): MigrationLedgerStatus = assertNotNull(ledger.status())

    /**
     * 寫入一個照片暫存檔
     *
     * @param content 照片的內容
     * @return 暫存檔的路徑
     */
    fun stagePhoto(content: String): String =
        "${location.photoStagingDirectory}/${Uuid.random()}".also { writeFile(it, content) }

    /**
     * 列出照片目錄裡的檔案
     *
     * @return 檔名的集合，不含暫存目錄
     */
    fun storedPhotoNames(): Set<String> = storedPhotoNames(location)

    /** 關閉資料庫並刪除暫存目錄 */
    suspend fun delete() {
        handle.close()
        NSFileManager.defaultManager.removeItemAtPath(root, error = null)
    }
}

/**
 * 在暫存目錄執行 [block]，結束後刪除
 *
 * @param block 在新的測試帳本裡執行的區塊
 */
internal suspend fun withTestLedger(block: suspend MigrationTestLedger.() -> Unit) {
    val ledger = MigrationTestLedger()
    try {
        ledger.block()
    } finally {
        ledger.delete()
    }
}

/**
 * 改寫這個測試帳本的資料庫檔頭記錄的 schema 版本 (偏移 60 起的 4 個位元組)；資料庫要先關閉
 *
 * @param version 新的版本，只寫入最後一個位元組
 */
internal fun MigrationTestLedger.overwriteSchemaVersion(version: Byte) {
    val databasePath = "${location.databaseDirectory}/BuyLedger-shared.db"
    // 關閉時內容已寫回主檔，留下的 `-wal` 會蓋掉改過的檔頭
    for (suffix in listOf("-wal", "-shm")) SystemFileSystem.delete(Path(databasePath + suffix), mustExist = false)
    val content = SystemFileSystem.source(Path(databasePath)).buffered().use { it.readByteArray() }
    content[63] = version
    SystemFileSystem.sink(Path(databasePath)).buffered().use { it.write(content) }
}

/**
 * 列出 [location] 的照片目錄裡的檔案
 *
 * @param location 共用資料庫與照片的位置
 * @return 檔名的集合，不含暫存目錄
 */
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

/**
 * 以 UTF-8 覆寫 [path]，上層目錄不存在時先建立
 *
 * @param path 要寫入的檔案路徑
 * @param content 要寫入的文字
 */
internal fun writeFile(path: String, content: String) {
    Path(path).parent?.let(SystemFileSystem::createDirectories)
    SystemFileSystem.sink(Path(path)).buffered().use { it.write(content.encodeToByteArray()) }
}

/**
 * 以 UTF-8 讀出 [path] 的內容
 *
 * @param path 檔案路徑
 * @return 檔案的文字內容
 */
internal fun readFile(path: String): String =
    SystemFileSystem.source(Path(path)).buffered().use { it.readByteArray() }.decodeToString()

/**
 * 刪除 [path] 的檔案
 *
 * @param path 檔案路徑
 */
internal fun deleteFile(path: String) = SystemFileSystem.delete(Path(path))

/**
 * 檢查 [path] 是否存在
 *
 * @param path 要檢查的路徑
 * @return 存在時為 `true`
 */
internal fun fileExists(path: String): Boolean = SystemFileSystem.exists(Path(path))

/**
 * 把檔案的修改時間設為 [days] 天前
 *
 * @param path 要修改的檔案路徑
 * @param days 往前推的天數
 * @return 設定的修改時間 (epoch 秒)
 */
internal fun ageFile(path: String, days: Int): Double {
    val time = (Clock.System.now() - days.days).epochSeconds.toDouble()
    val attributes = mapOf<Any?, Any?>(NSFileModificationDate to NSDate.dateWithTimeIntervalSince1970(time))
    NSFileManager.defaultManager.setAttributes(attributes, ofItemAtPath = path, error = null)
    assertEquals(time, modificationTime(path))
    return time
}

/**
 * 讀出檔案的修改時間
 *
 * @param path 檔案路徑
 * @return 修改時間 (epoch 秒)；讀不到時為 `null`
 */
internal fun modificationTime(path: String): Double? =
    (NSFileManager.defaultManager.attributesOfItemAtPath(path, error = null)?.get(NSFileModificationDate) as? NSDate)
        ?.timeIntervalSince1970

/**
 * 取出 [PersistenceResult] 的成功內容；失敗時測試失敗並顯示原因
 *
 * @param T 內容的型別
 * @return 成功時的內容
 */
internal fun <T> PersistenceResult<T>.valueOrFail(): T = assertIs<PersistenceResult.Success<T>>(this, "$this").value
