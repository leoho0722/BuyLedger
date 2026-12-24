@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.CreateDatabaseResult
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.MigrationMetaKey
import com.leoho.buyledger.shared.data.MigrationStateRepository
import com.leoho.buyledger.shared.data.OpenDatabaseResult
import kotlin.time.Clock
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.withContext
import kotlinx.io.files.Path

/**
 * 清空或移開共用資料庫的唯一入口
 *
 * @param makeDetachedHandle 建立另一個資料庫連線，用來讀取被移開的資料庫
 */
public class LedgerReset internal constructor(
    private val handle: DatabaseHandle,
    private val location: LedgerStorageLocation,
    private val clock: Clock,
    private val makeDetachedHandle: () -> DatabaseHandle,
) {

    private val state = MigrationStateRepository(handle)

    /**
     * 把整個共用資料庫目錄改名為同一層的 [targetName]，並在原本的位置建立空的資料庫
     *
     * 每一步都可以重做：中斷後以同一個名稱再呼叫一次，結果和一次完成相同。
     * 呼叫之前要先在遷移狀態檔記下 [targetName]，而且還沒有畫面使用共用資料庫
     */
    public suspend fun moveAside(targetName: String): MoveAsideResult {
        val target = targetDirectory(targetName) ?: return MoveAsideResult.DIRECTORY_NOT_MOVED
        if (!handle.moveDirectory(location, target).isSuccess) return MoveAsideResult.DIRECTORY_NOT_MOVED
        if (!handle.openOrCreate(location)) return MoveAsideResult.DATABASE_NOT_CREATED
        val isCopied = copyRetainedState(targetName, location.moved(target))
        return if (isCopied) MoveAsideResult.MOVED else MoveAsideResult.STATE_NOT_COPIED
    }

    /**
     * 清空帳本與匯入完成的標記，保留照片檔與其餘的遷移狀態
     *
     * 共用資料庫是主要來源，或曾經是而資料還沒有寫回時拒絕：這時清空會遺失只存在這裡的資料
     */
    internal suspend fun clearLedger(): ClearLedgerResult = findClearObstacle()
        ?: if (state.clearLedgerTables().isSuccess) ClearLedgerResult.CLEARED else ClearLedgerResult.FAILED

    /** 現在不能清空帳本的原因，可以清空時為 `null`；不改動任何內容 */
    internal suspend fun findClearObstacle(): ClearLedgerResult? {
        val values = state.values().valueOrNull() ?: return ClearLedgerResult.FAILED
        return if (values.isLedgerPrimary()) ClearLedgerResult.REFUSED else null
    }

    /** 讀不懂時間時當作仍是主要來源 */
    private fun Map<MigrationMetaKey, String>.isLedgerPrimary(): Boolean {
        val switchedAt = this[MigrationMetaKey.PRIMARY_SWITCHED_AT] ?: return false
        val landedAtMillis = this[MigrationMetaKey.LANDED_AT]?.toLongOrNull() ?: return true
        val switchedAtMillis = switchedAt.toLongOrNull() ?: return true
        return landedAtMillis <= switchedAtMillis
    }

    /** 移開後的目錄；名稱不能用，或照片不在資料庫目錄裡而不會一起移開時為 `null` */
    private fun targetDirectory(name: String): String? {
        val source = Path(location.databaseDirectory)
        val parent = source.parent ?: return null
        val isUsableName = name.isNotEmpty() && '/' !in name && name != "." && name != ".." && name != source.name
        val containsPhotos = location.photosDirectory.startsWith("$source/")
        return if (isUsableName && containsPhotos) Path(parent, name).toString() else null
    }

    /** 把被移開的資料庫裡的遷移狀態帶到新的資料庫；讀不出來時記下這件事，不讓移開失敗 */
    private suspend fun copyRetainedState(targetName: String, retired: LedgerStorageLocation): Boolean {
        val detachedHandle = makeDetachedHandle()
        val retainedState = try {
            when (detachedHandle.openExisting(retired)) {
                OpenDatabaseResult.Missing -> return true
                OpenDatabaseResult.Opened -> MigrationStateRepository(detachedHandle).fetchRetainedState().valueOrNull()
                else -> null
            }
        } finally {
            withContext(NonCancellable) { detachedHandle.close() }
        }
        if (retainedState != null) return state.insertMissing(retainedState).isSuccess
        val code = SharedFindingCode.MIGRATION_META_LOST.code
        val finding = MigrationFinding(code, entity = "", reference = targetName, detail = "")
        return state.addIssues(listOf(finding).toIssues(clock)).isSuccess
    }

    /** 資料庫目錄改名為 [target] 之後的位置 */
    private fun LedgerStorageLocation.moved(target: String) = LedgerStorageLocation(
        databaseDirectory = target,
        photosDirectory = Path(target, photosDirectory.removePrefix("${Path(databaseDirectory)}/")).toString(),
    )
}

/** 建立 [LedgerReset]；不寫成公開的建構式，Swift 才不會看到資料庫的型別 */
public fun makeLedgerReset(
    handle: DatabaseHandle,
    location: LedgerStorageLocation,
    clock: Clock,
    makeDetachedHandle: () -> DatabaseHandle,
): LedgerReset = LedgerReset(handle, location, clock, makeDetachedHandle)

/** 開啟 [location] 的資料庫，還沒有時建立；回傳之後是否可以讀寫 */
internal suspend fun DatabaseHandle.openOrCreate(location: LedgerStorageLocation): Boolean =
    when (openExisting(location)) {
        OpenDatabaseResult.Opened, OpenDatabaseResult.AlreadyOpen -> true
        OpenDatabaseResult.Missing -> create(location) == CreateDatabaseResult.Created
        is OpenDatabaseResult.NewerSchema, is OpenDatabaseResult.Unreadable -> false
    }

/** [LedgerReset.moveAside] 的結果；沒有完成時以同一個名稱再呼叫一次會接著做 */
public enum class MoveAsideResult {

    /** 已移開，原本的位置是空的資料庫 */
    MOVED,

    /** 目錄沒有改名：目標的名稱不能用，或檔案系統回報失敗 */
    DIRECTORY_NOT_MOVED,

    /** 已改名，但沒有建立新的資料庫，例如空間不足 */
    DATABASE_NOT_CREATED,

    /** 新的資料庫已建立，但遷移狀態沒有寫進去 */
    STATE_NOT_COPIED,
}

/** [LedgerReset.clearLedger] 的結果 */
internal enum class ClearLedgerResult {
    CLEARED,

    /** 共用資料庫有只存在這裡的資料 */
    REFUSED,

    /** 資料庫沒有開啟，或讀寫失敗 */
    FAILED,
}
