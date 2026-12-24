package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver
import com.leoho.buyledger.shared.data.photo.PhotoDirectory
import com.leoho.buyledger.shared.data.photo.PhotoFiles
import com.leoho.buyledger.shared.data.photo.synchronizeToStorage
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import kotlin.time.Clock
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem

/**
 * 共用資料庫連線的唯一擁有者
 *
 * 所有讀寫依序執行，一次只有一個。repository 每次操作都向它取得連線，不自己保存，
 * 所以關閉後再開啟另一個位置時，既有的 repository 會用到新的資料庫
 *
 * @param clock 清理照片時判斷檔案存放多久
 * @param dispatcher 執行資料庫讀寫的執行緒，不可以是主執行緒
 */
public class DatabaseHandle(
    private val driverFactory: DriverFactory,
    private val clock: Clock,
    private val dispatcher: CoroutineDispatcher,
) {

    private val mutex = Mutex()

    /** 目前的連線，關閉時為 `null`；只在持有 [mutex] 時讀寫 */
    private var connection: Connection? = null

    /** 開啟既有的資料庫；檔案不存在時不建立任何檔案 */
    public suspend fun openExisting(location: LedgerStorageLocation): OpenDatabaseResult = exclusively {
        when {
            connection != null -> OpenDatabaseResult.AlreadyOpen
            !SystemFileSystem.exists(Path(location.databasePath)) -> OpenDatabaseResult.Missing
            else -> openExistingFile(location)
        }
    }

    /** 建立空的資料庫；建立到一半被中斷的檔案會接著建完 */
    @LedgerLifecycleApi
    public suspend fun create(location: LedgerStorageLocation): CreateDatabaseResult = exclusively {
        when {
            connection != null -> CreateDatabaseResult.AlreadyOpen
            hasSchemaOrIsUnreadable(location) -> CreateDatabaseResult.AlreadyExists
            else -> createFile(location)
        }
    }

    /** 等進行中的操作結束後關閉連線；之後的操作都失敗，直到再次開啟 */
    public suspend fun close() {
        exclusively { closeConnection() }
    }

    /**
     * 關閉連線，再把 [location] 的資料庫目錄改名為 [targetDirectory]；之後要再開啟或建立才能讀寫
     *
     * [targetDirectory] 已經存在，或原本的目錄不存在時不改名，所以中斷後可以重做
     */
    @LedgerLifecycleApi
    public suspend fun moveDirectory(
        location: LedgerStorageLocation,
        targetDirectory: String,
    ): PersistenceResult<Unit> = exclusively {
        closeConnection()
        catchingFailure(PersistenceFailure::SaveFailed) {
            val source = Path(location.databaseDirectory)
            val target = Path(targetDirectory)
            if (!SystemFileSystem.exists(target) && SystemFileSystem.exists(source)) {
                SystemFileSystem.atomicMove(source, target)
            }
            target.parent?.let(::synchronizeToStorage)
            Unit
        }
    }

    /**
     * 刪除沒有訂單使用、而且已放了一段時間的照片與暫存檔
     *
     * 開啟資料庫不會自動清理：匯入時照片比訂單先放好，要先讀出匯入是否完成才能決定。
     * App 每次啟動、確認帳本完整之後呼叫一次；沒有清完時資料庫照樣可以使用
     */
    public suspend fun cleanUpPhotos(): PersistenceResult<Unit> =
        access(PersistenceFailure::SaveFailed) { it.photos.cleanUp(clock.now()) }

    /** 檢查資料庫檔案有沒有毀損 */
    public suspend fun quickCheck(): QuickCheckResult = exclusively {
        val driver = connection?.driver ?: return@exclusively QuickCheckResult.DATABASE_UNAVAILABLE
        val report = try {
            driver.executeQuery(
                identifier = null,
                sql = "PRAGMA quick_check(1)",
                mapper = { cursor -> QueryResult.Value(if (cursor.next().value) cursor.getString(0) else null) },
                parameters = 0,
            ).value
        } catch (_: Exception) {
            null
        }
        if (report == "ok") QuickCheckResult.PASSED else QuickCheckResult.DAMAGED
    }

    /** 讀取資料；[block] 丟出的例外轉成失敗 */
    internal suspend fun <T> read(block: suspend (LedgerDatabase) -> T): PersistenceResult<T> =
        access(PersistenceFailure::FetchFailed) { block(it.database) }

    /** 讀取資料與照片檔；[block] 丟出的例外轉成失敗 */
    internal suspend fun <T> readPhotos(block: suspend (LedgerDatabase, PhotoFiles) -> T): PersistenceResult<T> =
        access(PersistenceFailure::FetchFailed) { block(it.database, it.photos) }

    /** 在一個交易內寫入資料；[block] 丟出例外時整個交易復原，並轉成失敗 */
    internal suspend fun <T> write(block: (LedgerDatabase) -> T): PersistenceResult<T> =
        access(PersistenceFailure::SaveFailed) { connection ->
            connection.database.transactionWithResult { block(connection.database) }
        }

    /** 寫入照片檔與資料；交易由 [PhotoFiles.write] 開始，因為照片檔要在交易之外放好與刪除 */
    internal suspend fun <T> writePhotos(block: suspend (LedgerDatabase, PhotoFiles) -> T): PersistenceResult<T> =
        access(PersistenceFailure::SaveFailed) { block(it.database, it.photos) }

    /**
     * 取得目前連線的照片目錄，放開鎖之後在 [dispatcher] 上執行 [block]；[block] 丟出的例外轉成失敗
     *
     * [block] 執行期間其他操作照常進行，可能刪除或換掉照片檔，也可能關閉連線
     */
    internal suspend fun <T> readPhotoDirectory(block: suspend (PhotoDirectory) -> T): PersistenceResult<T> {
        val directory = when (val result = access(PersistenceFailure::FetchFailed) { it.photos.directory }) {
            is PersistenceResult.Success -> result.value
            is PersistenceResult.Failure -> return result
        }
        return withContext(dispatcher) { catchingFailure(PersistenceFailure::FetchFailed) { block(directory) } }
    }

    private suspend fun <T> access(
        makeFailure: (Throwable) -> PersistenceFailure,
        block: suspend (Connection) -> T,
    ): PersistenceResult<T> = exclusively {
        val connection = connection
            ?: return@exclusively PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        catchingFailure(makeFailure) { block(connection) }
    }

    /**
     * 取得獨占權後執行 [block]
     *
     * 開始之後不受取消影響：已經提交的寫入若因為取消而沒有回傳結果，呼叫端會以為沒有寫入。
     * 兩層 `withContext` 不可以合併，切換執行緒的那一層在呼叫端已取消時會丟掉結果
     */
    private suspend fun <T> exclusively(block: suspend () -> T): T = mutex.withLock {
        withContext(NonCancellable) {
            withContext(dispatcher) { block() }
        }
    }

    private fun closeConnection() {
        val closing = connection
        connection = null
        closing?.driver?.closeQuietly()
    }

    private fun openExistingFile(location: LedgerStorageLocation): OpenDatabaseResult {
        val version = try {
            driverFactory.readSchemaVersion(location)
        } catch (error: Exception) {
            return OpenDatabaseResult.Unreadable(error)
        }
        return when {
            version == 0L -> OpenDatabaseResult.Missing
            version > LedgerDatabase.Schema.version -> OpenDatabaseResult.NewerSchema(version)
            else -> connect(location).fold(
                onSuccess = {
                    createStagingDirectory(location)
                    OpenDatabaseResult.Opened
                },
                onFailure = { OpenDatabaseResult.Unreadable(it) },
            )
        }
    }

    private fun hasSchemaOrIsUnreadable(location: LedgerStorageLocation): Boolean {
        if (!SystemFileSystem.exists(Path(location.databasePath))) return false
        return try {
            driverFactory.readSchemaVersion(location) != 0L
        } catch (_: Exception) {
            true
        }
    }

    private fun createFile(location: LedgerStorageLocation): CreateDatabaseResult {
        try {
            SystemFileSystem.createDirectories(Path(location.databaseDirectory))
            SystemFileSystem.createDirectories(Path(location.photoStagingDirectory))
        } catch (error: Exception) {
            return CreateDatabaseResult.Failed(error)
        }
        return connect(location).fold(
            onSuccess = { CreateDatabaseResult.Created },
            onFailure = { CreateDatabaseResult.Failed(it) },
        )
    }

    /** 建立連線並讀取一次；驅動可能到第一次查詢才開啟檔案，所以讀得到才算開啟 */
    private fun connect(location: LedgerStorageLocation): Result<Unit> {
        var driver: SqlDriver? = null
        return try {
            driver = driverFactory.open(location)
            val database = LedgerDatabase(driver)
            database.ledgerOrderQueries.countOrders().executeAsOne()
            connection = Connection(driver, database, PhotoFiles(location, database))
            Result.success(Unit)
        } catch (error: Exception) {
            driver?.closeQuietly()
            Result.failure(error)
        }
    }

    /** 補建照片目錄，還原備份之後可能不在；建不出來時訂單仍可讀寫，下次開啟會再試 */
    private fun createStagingDirectory(location: LedgerStorageLocation) {
        try {
            SystemFileSystem.createDirectories(Path(location.photoStagingDirectory))
        } catch (_: Exception) {
        }
    }

    /** 關閉不再使用的連線；失敗時已提交的內容仍在檔案或 `-wal` 裡，下次開啟會讀到 */
    private fun SqlDriver.closeQuietly() {
        try {
            close()
        } catch (_: Exception) {
        }
    }

    private class Connection(val driver: SqlDriver, val database: LedgerDatabase, val photos: PhotoFiles)
}
