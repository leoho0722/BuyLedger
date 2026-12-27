@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.CreateDatabaseResult
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.MigrationIssue
import com.leoho.buyledger.shared.data.MigrationMetaKey
import com.leoho.buyledger.shared.data.MigrationStateRepository
import com.leoho.buyledger.shared.data.OpenDatabaseResult
import kotlin.time.Clock
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.withContext
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem

/**
 * 清空或移開共用資料庫的唯一入口
 *
 * @property handle 共用資料庫的連線
 * @property location 共用資料庫與照片的位置
 * @property clock 問題紀錄時間的來源
 * @property makeDetachedHandle 建立另一個資料庫連線，用來讀取被移開的資料庫
 */
public class LedgerReset internal constructor(
    private val handle: DatabaseHandle,
    private val location: LedgerStorageLocation,
    private val clock: Clock,
    private val makeDetachedHandle: () -> DatabaseHandle,
) {

    /** 遷移狀態與問題的讀寫 */
    private val state = MigrationStateRepository(handle)

    /**
     * 把整個共用資料庫目錄改名為同一層的 [targetName]，並在原本的位置建立空的資料庫
     *
     * 每一步都可以重做：中斷後以同一個名稱再呼叫一次，結果和一次完成相同；
     * 改名之後新建的資料庫打不開時不再改名，每次都回傳 [MoveAsideResult.DATABASE_NOT_CREATED]。
     * 呼叫之前要先在遷移狀態檔記下 [targetName]，而且還沒有畫面使用共用資料庫
     *
     * @param targetName 改名後的目錄名，不是路徑
     * @param retirement 遷移狀態檔記錄的退役時間，寫進新的資料庫，優先於舊資料庫的紀錄；
     *     沒有時為 `null`，這時沿用舊資料庫的紀錄
     * @return 移開的結果
     */
    public suspend fun moveAside(targetName: String, retirement: LegacyStoreRetirement?): MoveAsideResult =
        moveAndRecreate(targetName) { retired -> copyRetainedState(targetName, retired, retirement) }

    /**
     * 和 [moveAside] 一樣改名並建立空的資料庫，但不開啟被移開的資料庫，也不帶走它的遷移狀態；
     * 有目錄被移開時，在新的資料庫記下遷移狀態遺失
     *
     * 開啟舊的資料庫可能讓 App 終止時使用；重做的規則和 [moveAside] 相同。
     * 呼叫之前要先在遷移狀態檔記下 [targetName]，而且還沒有畫面使用共用資料庫
     *
     * @param targetName 改名後的目錄名，不是路徑
     * @param retirement 遷移狀態檔記錄的退役時間，寫進新的資料庫；平台資料庫還沒有退役時為 `null`
     * @return 移開的結果
     */
    public suspend fun moveAsideWithoutOpening(
        targetName: String,
        retirement: LegacyStoreRetirement?,
    ): MoveAsideResult = moveAndRecreate(targetName) { retired ->
        val isMoved = SystemFileSystem.exists(Path(retired.databaseDirectory))
        writeKnownState(lostStateIssues(targetName).takeIf { isMoved }.orEmpty(), retirement)
    }

    /**
     * 清空帳本與隨帳本清除的遷移狀態 (見 [MigrationMetaKey.isClearedWithLedger])，保留照片檔與其餘的遷移狀態
     *
     * 共用資料庫是主要來源，或曾經是而還沒有改回平台資料庫時拒絕：這時清空會遺失只存在這裡的資料
     *
     * @return 清空、拒絕或失敗
     */
    internal suspend fun clearLedger(): ClearLedgerResult = findClearObstacle()
        ?: if (state.clearLedgerTables().isSuccess) ClearLedgerResult.CLEARED else ClearLedgerResult.FAILED

    /**
     * 檢查現在能不能清空帳本，不改動任何內容
     *
     * @return 不能清空的原因；可以清空時為 `null`
     */
    internal suspend fun findClearObstacle(): ClearLedgerResult? {
        val values = state.values().valueOrNull() ?: return ClearLedgerResult.FAILED
        return if (values.isLedgerPrimary()) ClearLedgerResult.REFUSED else null
    }

    /**
     * 依遷移狀態判斷共用資料庫是否仍是主要來源，包含曾經是而還沒有改回平台資料庫
     *
     * 讀不懂時間時當作仍是主要來源
     *
     * @return 沒有切換的時間，或改回的時間晚於切換的時間時為 `false`
     */
    private fun Map<MigrationMetaKey, String>.isLedgerPrimary(): Boolean {
        val switchedAt = this[MigrationMetaKey.PRIMARY_SWITCHED_AT] ?: return false
        val landedAtMillis = this[MigrationMetaKey.LANDED_AT]?.toLongOrNull() ?: return true
        val switchedAtMillis = switchedAt.toLongOrNull() ?: return true
        return landedAtMillis <= switchedAtMillis
    }

    /**
     * 把資料庫目錄改名、在原本的位置建立資料庫，再以 [carryState] 把被移開的資料庫的事寫進新的資料庫
     *
     * @param targetName 改名後的目錄名
     * @param carryState 收到被移開的資料庫與照片的位置，回傳要寫的內容是否已寫進新的資料庫
     * @return 移開的結果
     */
    private suspend fun moveAndRecreate(
        targetName: String,
        carryState: suspend (LedgerStorageLocation) -> Boolean,
    ): MoveAsideResult {
        val target = targetDirectory(targetName) ?: return MoveAsideResult.DIRECTORY_NOT_MOVED
        if (!handle.moveDirectory(location, target).isSuccess) return MoveAsideResult.DIRECTORY_NOT_MOVED
        if (!handle.openOrCreate(location)) return MoveAsideResult.DATABASE_NOT_CREATED
        val isCarried = carryState(location.moved(target))
        return if (isCarried) MoveAsideResult.MOVED else MoveAsideResult.STATE_NOT_COPIED
    }

    /**
     * 資料庫目錄移開後的路徑
     *
     * @param name 移開後的目錄名；不可以是空字串、`.`、`..`、含 `/` 或和資料庫目錄同名
     * @return 和資料庫目錄同一層的路徑；名稱不能用、資料庫目錄沒有上層，或照片不在資料庫目錄裡
     *     而不會一起移開時為 `null`
     */
    private fun targetDirectory(name: String): String? {
        val source = Path(location.databaseDirectory)
        val parent = source.parent ?: return null
        val isUsableName = name.isNotEmpty() && '/' !in name && name != "." && name != ".." && name != source.name
        val containsPhotos = location.photosDirectory.startsWith("$source/")
        return if (isUsableName && containsPhotos) Path(parent, name).toString() else null
    }

    /**
     * 把被移開的資料庫裡的遷移狀態帶到新的資料庫；讀不出來時記下這件事，不讓移開失敗
     *
     * @param targetName 移開後的目錄名，讀不出狀態時寫在問題裡
     * @param retired 被移開的資料庫與照片的位置
     * @param retirement 要優先於舊資料庫寫入的退役紀錄；沒有時為 `null`
     * @return 保留的狀態、遺失的紀錄或退役的紀錄是否已寫進新的資料庫
     */
    private suspend fun copyRetainedState(
        targetName: String,
        retired: LedgerStorageLocation,
        retirement: LegacyStoreRetirement?,
    ): Boolean {
        val detachedHandle = makeDetachedHandle()
        val retainedState = try {
            when (detachedHandle.openExisting(retired)) {
                OpenDatabaseResult.Missing -> return writeKnownState(issues = emptyList(), retirement)
                OpenDatabaseResult.Opened -> MigrationStateRepository(detachedHandle).fetchRetainedState().valueOrNull()
                else -> null
            }
        } finally {
            withContext(NonCancellable) { detachedHandle.close() }
        }
        if (retainedState == null) return writeKnownState(lostStateIssues(targetName), retirement)
        // 先寫狀態檔的退役紀錄，舊資料庫的狀態只補上還沒有的部分
        return writeKnownState(issues = emptyList(), retirement) && state.insertMissing(retainedState).isSuccess
    }

    /**
     * 在新的資料庫寫入不必讀舊資料庫就知道的狀態，同一個交易；重複呼叫的結果相同
     *
     * @param issues 要記錄的問題
     * @param retirement 平台資料庫退役的紀錄；沒有時為 `null`
     * @return 是否寫進新的資料庫
     */
    private suspend fun writeKnownState(issues: List<MigrationIssue>, retirement: LegacyStoreRetirement?): Boolean =
        state.edit {
            addIssues(issues)
            if (retirement != null) setRetirement(retirement)
        }.isSuccess

    /**
     * 遷移狀態遺失的問題
     *
     * @param targetName 移開後的目錄名，寫在問題裡
     * @return 要寫進新的資料庫的問題
     */
    private fun lostStateIssues(targetName: String): List<MigrationIssue> {
        val code = SharedFindingCode.MIGRATION_META_LOST.code
        return listOf(MigrationFinding(code, entity = "", reference = targetName, detail = "")).toIssues(clock)
    }

    /**
     * 資料庫目錄改名為 [target] 之後的位置
     *
     * @param target 改名後的資料庫目錄
     * @return 新的位置；照片目錄在資料庫目錄裡的相對位置不變
     */
    private fun LedgerStorageLocation.moved(target: String) = LedgerStorageLocation(
        databaseDirectory = target,
        photosDirectory = Path(target, photosDirectory.removePrefix("${Path(databaseDirectory)}/")).toString(),
    )
}

/**
 * 建立 [LedgerReset]；不寫成公開的建構式，Swift 才不會看到資料庫的型別
 *
 * @param handle 共用資料庫的連線
 * @param location 共用資料庫與照片的位置
 * @param clock 問題紀錄時間的來源
 * @param makeDetachedHandle 建立另一個資料庫連線，用來讀取被移開的資料庫
 * @return 新的 [LedgerReset]
 */
public fun makeLedgerReset(
    handle: DatabaseHandle,
    location: LedgerStorageLocation,
    clock: Clock,
    makeDetachedHandle: () -> DatabaseHandle,
): LedgerReset = LedgerReset(handle, location, clock, makeDetachedHandle)

/**
 * 以這個連線開啟 [location] 的資料庫，還沒有時建立
 *
 * @param location 資料庫與照片的位置
 * @return 之後是否可以讀寫；schema 較新、打不開或建立失敗時為 `false`
 */
internal suspend fun DatabaseHandle.openOrCreate(location: LedgerStorageLocation): Boolean =
    when (openExisting(location)) {
        OpenDatabaseResult.Opened, OpenDatabaseResult.AlreadyOpen -> true
        OpenDatabaseResult.Missing -> create(location) == CreateDatabaseResult.Created
        is OpenDatabaseResult.NewerSchema, is OpenDatabaseResult.Unreadable -> false
    }

/** [LedgerReset.moveAside] 與 [LedgerReset.moveAsideWithoutOpening] 的結果；沒有完成時以同一個名稱再呼叫一次會接著做 */
public enum class MoveAsideResult {

    /** 已移開，原本的位置是空的資料庫 */
    MOVED,

    /** 目錄沒有改名：目標的名稱不能用，或檔案系統回報失敗 */
    DIRECTORY_NOT_MOVED,

    /** 已改名，但沒有建立新的資料庫，例如空間不足 */
    DATABASE_NOT_CREATED,

    /** 新的資料庫已建立，但帶過來的遷移狀態、遺失狀態的問題或退役的紀錄沒有寫進去 */
    STATE_NOT_COPIED,
}

/** [LedgerReset.clearLedger] 的結果 */
internal enum class ClearLedgerResult {

    /** 帳本與隨帳本清除的遷移狀態已清空 */
    CLEARED,

    /** 共用資料庫有只存在這裡的資料 */
    REFUSED,

    /** 資料庫沒有開啟，或讀寫失敗 */
    FAILED,
}
