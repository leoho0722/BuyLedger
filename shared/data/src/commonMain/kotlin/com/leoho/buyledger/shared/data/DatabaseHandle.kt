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
 * @property driverFactory 讀取 schema 版本與開啟資料庫的平台實作
 * @property clock 清理照片時判斷檔案存放多久
 * @property dispatcher 執行資料庫讀寫的執行緒，不可以是主執行緒
 */
public class DatabaseHandle @LedgerAssemblyApi constructor(
    private val driverFactory: DriverFactory,
    private val clock: Clock,
    private val dispatcher: CoroutineDispatcher,
) {

    /** 帳本內容的變更序號，換成另一個資料庫時也會前進 */
    public val changes: LedgerChanges = LedgerChanges()

    /** 讓讀寫與開關連線依序執行的鎖 */
    private val mutex = Mutex()

    /** 目前的連線，關閉時為 `null`；只在持有 [mutex] 時讀寫 */
    private var connection: Connection? = null

    /**
     * 開啟既有的資料庫；檔案不存在時不建立任何檔案
     *
     * @param location 資料庫與照片的位置
     * @return 開啟的結果；已經開啟任何位置的資料庫時是 [OpenDatabaseResult.AlreadyOpen]
     */
    public suspend fun openExisting(location: LedgerStorageLocation): OpenDatabaseResult = exclusively {
        when {
            connection != null -> OpenDatabaseResult.AlreadyOpen
            !SystemFileSystem.exists(Path(location.databasePath)) -> OpenDatabaseResult.Missing
            else -> openExistingFile(location)
        }
    }

    /**
     * 建立空的資料庫；建立到一半被中斷的檔案會接著建完
     *
     * @param location 資料庫與照片的位置
     * @return 建立的結果，成功時資料庫已經開啟
     */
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
     *
     * @param location 目前的資料庫位置
     * @param targetDirectory 改名後的目錄路徑
     * @return 改名的結果，不需改名也算成功；檔案系統操作失敗時是 [PersistenceFailure.SaveFailed]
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
     *
     * @return 清理的結果；個別檔案刪不掉不算失敗
     */
    public suspend fun cleanUpPhotos(): PersistenceResult<Unit> =
        access(PersistenceFailure::SaveFailed) { it.photos.cleanUp(clock.now()) }

    /**
     * 檢查資料庫檔案有沒有毀損
     *
     * @return 檢查的結果；沒有開啟時是 [QuickCheckResult.DATABASE_UNAVAILABLE]，檢查本身執行失敗時是 [QuickCheckResult.DAMAGED]
     */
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

    /**
     * 讀取資料；[block] 丟出的例外轉成失敗
     *
     * @param T [block] 回傳值的型別
     * @param block 以目前的資料庫執行的讀取
     * @return [block] 的回傳值，或失敗原因
     */
    internal suspend fun <T> read(block: suspend (LedgerDatabase) -> T): PersistenceResult<T> =
        access(PersistenceFailure::FetchFailed) { block(it.database) }

    /**
     * 讀取資料與照片檔；[block] 丟出的例外轉成失敗
     *
     * @param T [block] 回傳值的型別
     * @param block 以目前的資料庫與照片檔執行的讀取
     * @return [block] 的回傳值，或失敗原因
     */
    internal suspend fun <T> readPhotos(block: suspend (LedgerDatabase, PhotoFiles) -> T): PersistenceResult<T> =
        access(PersistenceFailure::FetchFailed) { block(it.database, it.photos) }

    /**
     * 在一個交易內寫入資料；[block] 丟出例外時整個交易復原，並轉成失敗
     *
     * @param T [block] 回傳值的型別
     * @param block 在交易內執行的寫入
     * @return [block] 的回傳值，或失敗原因
     */
    internal suspend fun <T> write(block: (LedgerDatabase) -> T): PersistenceResult<T> =
        access(PersistenceFailure::SaveFailed) { connection ->
            connection.database.transactionWithResult { block(connection.database) }
        }

    /**
     * 在一個交易內執行一筆帳本寫入；沒有新增、改寫或刪除任何資料列時，改成沒有寫入的結果
     *
     * 以相同內容改寫資料列也算有改變，讀取端只會多讀一次
     *
     * @param T 寫入的回傳值型別
     * @param block 在交易內執行的寫入
     * @return [block] 的結果，或失敗原因
     */
    internal suspend fun <T> commit(
        block: (LedgerDatabase) -> LedgerCommit<T>,
    ): PersistenceResult<LedgerCommit<T>> = write { database ->
        val queries = database.changeCountQueries
        val initialCount = queries.totalChanges().executeAsOne()
        val commit = block(database)
        if (queries.totalChanges().executeAsOne() == initialCount) LedgerCommit.unchanged(commit.value) else commit
    }

    /**
     * 寫入照片檔與資料；交易由 [PhotoFiles.write] 開始，因為照片檔要在交易之外放好與刪除
     *
     * @param T [block] 回傳值的型別
     * @param block 以目前的資料庫與照片檔執行的寫入
     * @return [block] 的回傳值，或失敗原因
     */
    internal suspend fun <T> writePhotos(block: suspend (LedgerDatabase, PhotoFiles) -> T): PersistenceResult<T> =
        access(PersistenceFailure::SaveFailed) { block(it.database, it.photos) }

    /**
     * 取得目前連線的照片目錄，放開鎖之後在 [dispatcher] 上執行 [block]；[block] 丟出的例外轉成失敗
     *
     * [block] 執行期間其他操作照常進行，可能刪除或換掉照片檔，也可能關閉連線
     *
     * @param T [block] 回傳值的型別
     * @param block 讀取照片目錄的工作
     * @return [block] 的回傳值，或失敗原因
     */
    internal suspend fun <T> readPhotoDirectory(block: suspend (PhotoDirectory) -> T): PersistenceResult<T> {
        val directory = when (val result = access(PersistenceFailure::FetchFailed) { it.photos.directory }) {
            is PersistenceResult.Success -> result.value
            is PersistenceResult.Failure -> return result
        }
        return withContext(dispatcher) { catchingFailure(PersistenceFailure::FetchFailed) { block(directory) } }
    }

    /**
     * 取得獨占權後，以目前的連線執行 [block]
     *
     * @param T [block] 回傳值的型別
     * @param makeFailure 不是 [PersistenceFailureException] 的例外對應的失敗原因
     * @param block 要在連線上執行的工作
     * @return [block] 的回傳值，或失敗原因；沒有連線時是 [PersistenceFailure.DatabaseUnavailable]
     */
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
     *
     * @param T [block] 回傳值的型別
     * @param block 獨占期間在 [dispatcher] 上執行的工作
     * @return [block] 的回傳值
     */
    private suspend fun <T> exclusively(block: suspend () -> T): T = mutex.withLock {
        withContext(NonCancellable) {
            withContext(dispatcher) { block() }
        }
    }

    /** 關閉並捨棄目前的連線，沒有連線時什麼都不做；只在持有 [mutex] 時呼叫 */
    private fun closeConnection() {
        val closing = connection ?: return
        connection = null
        closing.driver.closeQuietly()
        changes.advance()
    }

    /**
     * 依檔案的 schema 版本決定是否開啟，開啟成功後補建照片暫存目錄
     *
     * @param location 資料庫與照片的位置，資料庫檔案要已經存在
     * @return 開啟的結果；schema 版本是 0 時是 [OpenDatabaseResult.Missing]
     */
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

    /**
     * 判斷 [location] 是否已有不可以更動的資料庫
     *
     * @param location 資料庫與照片的位置
     * @return 檔案存在，而且已建立過 schema 或讀不出版本時為 `true`
     */
    private fun hasSchemaOrIsUnreadable(location: LedgerStorageLocation): Boolean {
        if (!SystemFileSystem.exists(Path(location.databasePath))) return false
        return try {
            driverFactory.readSchemaVersion(location) != 0L
        } catch (_: Exception) {
            true
        }
    }

    /**
     * 建立資料庫目錄與照片暫存目錄，再開啟連線
     *
     * @param location 資料庫與照片的位置
     * @return 建立的結果；建立目錄或開啟失敗時是 [CreateDatabaseResult.Failed]
     */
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

    /**
     * 建立連線並讀取一次；驅動可能到第一次查詢才開啟檔案，所以讀得到才算開啟
     *
     * @param location 資料庫與照片的位置
     * @return 成功時 [connection] 已經設定；失敗時帶原本的例外，建立到一半的連線已關閉
     */
    private fun connect(location: LedgerStorageLocation): Result<Unit> {
        var driver: SqlDriver? = null
        return try {
            driver = driverFactory.open(location)
            val database = LedgerDatabase(driver)
            database.ledgerOrderQueries.countOrders().executeAsOne()
            connection = Connection(driver, database, PhotoFiles(location, database))
            changes.advance()
            Result.success(Unit)
        } catch (error: Exception) {
            driver?.closeQuietly()
            Result.failure(error)
        }
    }

    /**
     * 補建照片目錄，還原備份之後可能不在；建不出來時訂單仍可讀寫，下次開啟會再試
     *
     * @param location 資料庫與照片的位置
     */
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

    /**
     * 一個開啟中的連線
     *
     * @property driver 資料庫驅動
     * @property database 建立在 [driver] 上的資料庫
     * @property photos 這個資料庫的照片檔
     */
    private class Connection(val driver: SqlDriver, val database: LedgerDatabase, val photos: PhotoFiles)
}
