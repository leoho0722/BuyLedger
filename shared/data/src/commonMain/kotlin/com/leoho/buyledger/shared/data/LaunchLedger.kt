@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.PhotoRef
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem

/**
 * 啟動準備對帳本做的事，兩個平台共用；只有平台的啟動準備可以呼叫，其他地方呼叫會在使用途中建立或移開帳本
 *
 * 失敗都以回傳值表示，沒有通過時不建立也不修改原本的帳本
 */
public interface LaunchLedger {

    /**
     * 帳本的資料庫檔案在不在原本的位置；不開啟它，會讀取檔案系統
     *
     * @return 檔案存在時為 `true`，內容可以不完整
     */
    public fun hasDatabaseFile(): Boolean

    /**
     * 開啟既有的帳本，版本較舊時先升級，再檢查有沒有毀損；沒有帳本時不建立任何檔案
     *
     * @return 可以使用、沒有帳本，或不能使用的原因
     */
    public suspend fun openAndCheck(): LaunchLedgerResult

    /**
     * 建立並開啟空的帳本；建立到一半被中斷的檔案會接著建完
     *
     * @return 可以使用，或 [LaunchFailureReason.NOT_CREATED]
     */
    public suspend fun create(): LaunchLedgerResult

    /** 刪除沒有訂單使用的照片；沒有清完時帳本照樣可以使用 */
    public suspend fun cleanUpPhotos()

    /**
     * 查看開啟的帳本有沒有訂單，以及訂單引用的照片檔都在不在；只比對照片的大小
     *
     * @return 帳本的內容
     */
    public suspend fun checkContents(): LaunchLedgerContents

    /**
     * 把整個帳本移到 [targetDirectory]，再於原本的位置建立並開啟空的帳本；可以重做，不開啟被移開的資料庫
     *
     * 呼叫的順序見 [moveLedgerAside]
     *
     * @param targetDirectory 移開後的目錄路徑
     * @return 移開的結果
     */
    public suspend fun moveAside(targetDirectory: String): MoveLedgerAsideResult
}

/** [LaunchLedger] 開啟或建立帳本的結果 */
public sealed interface LaunchLedgerResult {

    /** 帳本已經開啟，可以使用 */
    public data object Usable : LaunchLedgerResult

    /** 沒有帳本，也沒有內容遺失的跡象 */
    public data object Missing : LaunchLedgerResult

    /**
     * 帳本不能使用
     *
     * @property reason 不能使用的原因
     * @property errorType 造成失敗的例外的型別名稱，供診斷；不含例外的訊息，沒有例外時為 `null`
     */
    public data class Failed(val reason: LaunchFailureReason, val errorType: String?) : LaunchLedgerResult
}

/** [LaunchLedger.checkContents] 的結果 */
public enum class LaunchLedgerContents {

    /** 沒有任何訂單 */
    NO_ORDERS,

    /** 有訂單，但至少一張照片的檔案不在或大小不符 */
    PHOTOS_MISSING,

    /** 有訂單，照片檔也都在 */
    COMPLETE,

    /** 讀取失敗，不知道有沒有訂單 */
    UNKNOWN,
}

/**
 * 建立啟動準備使用的帳本入口
 *
 * @param handle 共用資料庫的連線
 * @param location 資料庫與照片的位置
 * @return 以 [handle] 開啟、建立與移開 [location] 的入口
 */
@LedgerAssemblyApi
public fun makeLaunchLedger(handle: DatabaseHandle, location: LedgerStorageLocation): LaunchLedger =
    SharedLaunchLedger(handle, location)

/**
 * 以共用資料庫的連線實作的 [LaunchLedger]
 *
 * @property handle 共用資料庫的連線
 * @property location 資料庫與照片的位置
 */
private class SharedLaunchLedger(private val handle: DatabaseHandle, private val location: LedgerStorageLocation) :
    LaunchLedger {

    /**
     * 帳本的資料庫檔案在不在原本的位置
     *
     * @return 檔案存在時為 `true`
     */
    override fun hasDatabaseFile(): Boolean = SystemFileSystem.exists(Path(location.databasePath))

    /**
     * 開啟既有的帳本並檢查
     *
     * @return 開啟與檢查的結果
     */
    override suspend fun openAndCheck(): LaunchLedgerResult = when (val opened = handle.openExisting(location)) {
        OpenDatabaseResult.Opened, OpenDatabaseResult.AlreadyOpen -> check()

        OpenDatabaseResult.Missing -> LaunchLedgerResult.Missing

        // 建立新的帳本會讓留下來的照片失去紀錄，之後被當成沒有訂單使用而刪除
        OpenDatabaseResult.ContentLost -> makeFailure(LaunchFailureReason.DAMAGED)

        is OpenDatabaseResult.NewerSchema -> makeFailure(LaunchFailureReason.NEWER_SCHEMA)

        is OpenDatabaseResult.Unreadable -> when (opened.reason) {
            UnreadableReason.DAMAGED -> makeFailure(LaunchFailureReason.DAMAGED, opened.cause)
            UnreadableReason.NOT_OPENED -> makeFailure(LaunchFailureReason.UNREADABLE, opened.cause)
            UnreadableReason.NOT_UPGRADED -> makeFailure(LaunchFailureReason.NOT_UPGRADED, opened.cause)
        }
    }

    /**
     * 建立並開啟空的帳本
     *
     * @return 建立的結果
     */
    override suspend fun create(): LaunchLedgerResult = when (val created = handle.create(location)) {
        CreateDatabaseResult.Created, CreateDatabaseResult.AlreadyOpen -> LaunchLedgerResult.Usable
        CreateDatabaseResult.AlreadyExists -> makeFailure(LaunchFailureReason.NOT_CREATED)
        is CreateDatabaseResult.Failed -> makeFailure(LaunchFailureReason.NOT_CREATED, created.cause)
    }

    /** 刪除沒有訂單使用的照片 */
    override suspend fun cleanUpPhotos() {
        handle.cleanUpPhotos()
    }

    /**
     * 查看有沒有訂單與照片檔
     *
     * @return 帳本的內容
     */
    override suspend fun checkContents(): LaunchLedgerContents {
        val result = handle.readPhotos { database, photos ->
            val queries = database.ledgerOrderQueries
            when {
                queries.countOrders().executeAsOne() == 0L -> LaunchLedgerContents.NO_ORDERS

                queries.selectPhotos().executeAsList().all {
                    photos.marked(PhotoRef(it.sha256, it.byteCount)).path != null
                } ->
                    LaunchLedgerContents.COMPLETE

                else -> LaunchLedgerContents.PHOTOS_MISSING
            }
        }
        return when (result) {
            is PersistenceResult.Success -> result.value
            is PersistenceResult.Failure -> LaunchLedgerContents.UNKNOWN
        }
    }

    /**
     * 移開帳本並建立空的帳本
     *
     * @param targetDirectory 移開後的目錄路徑
     * @return 移開的結果
     */
    override suspend fun moveAside(targetDirectory: String): MoveLedgerAsideResult =
        moveLedgerAside(handle, location, targetDirectory)

    /**
     * 檢查剛開啟的帳本
     *
     * @return 可以使用，或檢查沒有通過、沒有完成
     */
    private suspend fun check(): LaunchLedgerResult = when (handle.checkIntegrity()) {
        IntegrityCheckResult.PASSED -> LaunchLedgerResult.Usable

        IntegrityCheckResult.DAMAGED -> makeFailure(LaunchFailureReason.DAMAGED)

        IntegrityCheckResult.NOT_COMPLETED, IntegrityCheckResult.DATABASE_UNAVAILABLE ->
            makeFailure(LaunchFailureReason.UNREADABLE)
    }

    /**
     * 帳本不能使用的結果
     *
     * @param reason 不能使用的原因
     * @param cause 造成失敗的例外；沒有時為 `null`
     * @return 只帶有例外型別名稱的結果：例外的訊息可能有檔案路徑或帳本的內容
     */
    private fun makeFailure(reason: LaunchFailureReason, cause: Throwable? = null): LaunchLedgerResult =
        LaunchLedgerResult.Failed(reason, errorType = cause?.let { it::class.simpleName })
}
