@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.launch

import com.leoho.buyledger.shared.capabilities.AppLaunchPreparer
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LaunchReadinessEmitter
import com.leoho.buyledger.shared.capabilities.LaunchResolutionOption
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.data.CreateDatabaseResult
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.IntegrityCheckResult
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.MoveLedgerAsideResult
import com.leoho.buyledger.shared.data.OpenDatabaseResult
import com.leoho.buyledger.shared.data.UnreadableReason
import com.leoho.buyledger.shared.data.moveLedgerAside
import java.io.File
import java.io.IOException
import java.time.Instant
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.time.Clock
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.onEach
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** 啟動準備對共用資料庫做的事；`:app` 只有這個檔案可以建立或移開帳本 */
interface LaunchLedger {

    /**
     * 帳本的資料庫檔案在不在原本的位置；不開啟它，在讀寫檔案的派送器上呼叫
     *
     * @return 檔案存在時為 `true`，內容可以不完整
     */
    fun hasDatabaseFile(): Boolean

    /**
     * 開啟既有的帳本；沒有時不建立任何檔案
     *
     * @return 開啟的結果
     */
    suspend fun openExisting(): OpenDatabaseResult

    /**
     * 建立並開啟空的帳本
     *
     * @return 建立的結果
     */
    suspend fun create(): CreateDatabaseResult

    /**
     * 檢查開啟的資料庫有沒有毀損
     *
     * @return 檢查的結果
     */
    suspend fun checkIntegrity(): IntegrityCheckResult

    /** 刪除沒有訂單使用的照片；沒有清完時帳本照樣可以使用 */
    suspend fun cleanUpPhotos()

    /**
     * 把整個帳本移到 [target]，再於原本的位置建立並開啟空的帳本；可以重做，不開啟被移開的資料庫
     *
     * @param target 移開後的目錄
     * @return 移開的結果
     */
    suspend fun moveAside(target: File): MoveLedgerAsideResult
}

/**
 * 以共用資料庫的連線實作的 [LaunchLedger]
 *
 * @property handle 共用資料庫的連線
 * @property location 資料庫與照片的位置
 */
class SharedLaunchLedger(
    private val handle: DatabaseHandle,
    private val location: LedgerStorageLocation,
) : LaunchLedger {

    /**
     * 帳本的資料庫檔案在不在原本的位置
     *
     * @return 檔案存在時為 `true`
     */
    override fun hasDatabaseFile(): Boolean = File(location.databasePath).exists()

    /**
     * 開啟既有的帳本
     *
     * @return 開啟的結果
     */
    override suspend fun openExisting(): OpenDatabaseResult = handle.openExisting(location)

    /**
     * 建立並開啟空的帳本
     *
     * @return 建立的結果
     */
    override suspend fun create(): CreateDatabaseResult = handle.create(location)

    /**
     * 檢查開啟的資料庫有沒有毀損
     *
     * @return 檢查的結果
     */
    override suspend fun checkIntegrity(): IntegrityCheckResult = handle.checkIntegrity()

    /** 刪除沒有訂單使用的照片 */
    override suspend fun cleanUpPhotos() {
        handle.cleanUpPhotos()
    }

    /**
     * 移開帳本並建立空的帳本
     *
     * @param target 移開後的目錄
     * @return 移開的結果
     */
    override suspend fun moveAside(target: File): MoveLedgerAsideResult = moveLedgerAside(handle, location, target.path)
}

/**
 * Android 的啟動準備：開啟並檢查帳本，不能使用時由使用者決定要不要移開
 *
 * 只由 App 層級的 Store 呼叫，兩個函式都在主執行緒，不會同時執行
 *
 * @property ledger 對共用資料庫做的事
 * @property moveRecord 還沒做完的移開
 * @property movedAsideDirectory 放被移開的帳本的目錄，每一份是一個以時間命名的子目錄
 * @property clock 子目錄名稱的時間
 * @property ioDispatcher 讀寫紀錄檔的派送器
 * @property logWarning 記錄帳本不能使用與移開紀錄的失敗，內容不含路徑、使用者的資料與例外的訊息
 */
class AndroidLaunchPreparer(
    private val ledger: LaunchLedger,
    private val moveRecord: LedgerMoveRecord,
    private val movedAsideDirectory: File,
    private val clock: Clock,
    private val ioDispatcher: CoroutineDispatcher,
    private val logWarning: (String) -> Unit,
) : AppLaunchPreparer {

    /** 目前的結果，處置執行後也由它送出 */
    private val readiness = MutableStateFlow<LaunchReadiness>(LaunchReadiness.Preparing(isUpdatingData = false))

    /**
     * 目前的結果，第一個畫面與處置做完時使用
     *
     * @return 目前的結果，開始準備之前是還在判斷
     */
    override fun currentReadiness(): LaunchReadiness = readiness.value

    /**
     * 開始準備，並持續送出結果直到帳本可以使用
     *
     * @param emitter 接收結果的物件
     */
    override suspend fun observe(emitter: LaunchReadinessEmitter) {
        coroutineScope {
            launch { readiness.value = prepare() }
            readiness.onEach { emitter.emit(it) }.first { it is LaunchReadiness.DataAvailable }
        }
    }

    /**
     * 執行使用者選的處置，結果由 [observe] 送出
     *
     * @param resolutionCode [LedgerResolution.code]
     * @param explanation 使用者做選擇時的原因；和目前的不同時不執行
     */
    override suspend fun resolve(resolutionCode: String, explanation: String) {
        val current = readiness.value as? LaunchReadiness.NeedsResolution ?: return
        val isOffered = current.resolutions.any { it.code == resolutionCode }
        if (current.explanation != explanation || !isOffered) return
        readiness.value = LaunchReadiness.Preparing(isUpdatingData = true)
        readiness.value = when (resolutionCode) {
            LedgerResolution.MOVE_ASIDE.code -> moveAside(current)
            else -> retry(current)
        }
    }

    /**
     * 接著做完上次中斷的移開，或開啟帳本
     *
     * @return 帳本可以使用，或不能使用的原因
     */
    private suspend fun prepare(): LaunchReadiness {
        val unfinishedMove = findUnfinishedMove() ?: return openLedger()
        // 使用者已經決定移開，做完之前不再開啟原本的帳本
        return finishMove(unfinishedMove)
    }

    /**
     * 再試一次：帳本已經移開時接著建立新的，否則開啟原本的帳本
     *
     * @param current 使用者做選擇時的結果
     * @return 帳本可以使用，或不能使用的原因；原因和之前相同時標記為沒有做完
     */
    private suspend fun retry(current: LaunchReadiness.NeedsResolution): LaunchReadiness {
        val move = findUnfinishedMove()
        val result = when {
            move == null -> openLedger()
            isMoved(move) -> finishMove(move)
            // 之前選的移開還沒有開始，使用者改成再試一次，所以取消移開
            deleteMoveRecord() -> openLedger()
            else -> current
        }
        val hasSameReason = result is LaunchReadiness.NeedsResolution &&
            LedgerFailure.decode(result.explanation).reason == LedgerFailure.decode(current.explanation).reason
        return if (hasSameReason) result.copy(hasFailedResolution = true) else result
    }

    /**
     * 開啟既有的帳本，第一次啟動時建立
     *
     * @return 帳本可以使用，或不能使用的原因；不能使用時不建立也不修改任何檔案
     */
    private suspend fun openLedger(): LaunchReadiness = when (val opened = ledger.openExisting()) {
        OpenDatabaseResult.Opened, OpenDatabaseResult.AlreadyOpen -> checkLedger()
        OpenDatabaseResult.Missing -> when (val created = ledger.create()) {
            CreateDatabaseResult.Created, CreateDatabaseResult.AlreadyOpen -> dataAvailable
            CreateDatabaseResult.AlreadyExists -> needsResolution(LedgerFailure.Reason.NOT_CREATED)
            is CreateDatabaseResult.Failed -> needsResolution(LedgerFailure.Reason.NOT_CREATED, cause = created.cause)
        }
        // 建立新的帳本會讓留下來的照片失去紀錄，之後被當成沒有訂單使用而刪除
        OpenDatabaseResult.ContentLost -> needsResolution(LedgerFailure.Reason.DAMAGED)
        is OpenDatabaseResult.NewerSchema -> needsResolution(LedgerFailure.Reason.NEWER_SCHEMA)
        is OpenDatabaseResult.Unreadable -> when (opened.reason) {
            UnreadableReason.DAMAGED -> needsResolution(LedgerFailure.Reason.DAMAGED, cause = opened.cause)
            UnreadableReason.NOT_OPENED -> needsResolution(LedgerFailure.Reason.UNREADABLE, cause = opened.cause)
        }
    }

    /**
     * 檢查剛開啟的帳本，通過後清理照片
     *
     * @return 帳本可以使用，或檢查沒有通過、沒有完成
     */
    private suspend fun checkLedger(): LaunchReadiness = when (ledger.checkIntegrity()) {
        IntegrityCheckResult.PASSED -> {
            ledger.cleanUpPhotos()
            dataAvailable
        }
        IntegrityCheckResult.DAMAGED -> needsResolution(LedgerFailure.Reason.DAMAGED)
        IntegrityCheckResult.NOT_COMPLETED, IntegrityCheckResult.DATABASE_UNAVAILABLE ->
            needsResolution(LedgerFailure.Reason.UNREADABLE)
    }

    /**
     * 記下目標與原因，再移開帳本；上一次沒有做完時沿用同一個目標
     *
     * @param current 使用者做選擇時的結果，記不下來時再回報一次
     * @return 帳本可以使用，或沒有做完
     */
    private suspend fun moveAside(current: LaunchReadiness.NeedsResolution): LaunchReadiness {
        val move = findUnfinishedMove() ?: withContext(ioDispatcher) {
            try {
                LedgerMove(makeDirectoryName(), LedgerFailure.decode(current.explanation).reason)
                    .also(moveRecord::write)
            } catch (exception: IOException) {
                logWarning("沒有記下要移開的帳本：${exception::class.java.simpleName}")
                null
            }
        } ?: return current.copy(hasFailedResolution = true)
        return finishMove(move)
    }

    /**
     * 移開帳本並建立空的帳本，做完才刪除紀錄；每次都可以重做
     *
     * @param move 目標與移開之前的原因
     * @return 帳本可以使用，或沒有做完
     */
    private suspend fun finishMove(move: LedgerMove): LaunchReadiness {
        return when (ledger.moveAside(directoryOf(move))) {
            MoveLedgerAsideResult.MOVED -> {
                // 刪不掉時，下次啟動會看出已經做完
                deleteMoveRecord()
                checkLedger()
            }
            MoveLedgerAsideResult.DIRECTORY_NOT_MOVED ->
                needsResolution(move.reason, hasFailedResolution = true, hasUnfinishedMove = true)
            MoveLedgerAsideResult.DATABASE_NOT_CREATED ->
                needsResolution(LedgerFailure.Reason.NOT_CREATED, hasFailedResolution = true)
        }
    }

    /**
     * 尋找還沒做完的移開；其實已經做完，只是紀錄沒有刪掉時，刪除紀錄
     *
     * @return 還沒做完的移開；沒有紀錄或已經做完時為 `null`
     */
    private suspend fun findUnfinishedMove(): LedgerMove? {
        val move = withContext(ioDispatcher) { moveRecord.read() } ?: return null
        val isFinished = isMoved(move) && withContext(ioDispatcher) { ledger.hasDatabaseFile() }
        if (!isFinished) return move
        // 刪不掉也不影響開啟：目標與新的帳本都在，之後每次啟動都是同樣的結果，再次移開時會換成新的紀錄
        deleteMoveRecord()
        return null
    }

    /**
     * 帳本是不是已經離開原本的位置
     *
     * @param move 記下的移開
     * @return 目標目錄存在時為 `true`
     */
    private suspend fun isMoved(move: LedgerMove): Boolean =
        withContext(ioDispatcher) { directoryOf(move).exists() }

    /**
     * 移開後的目錄
     *
     * @param move 記下的移開
     * @return 目錄的路徑
     */
    private fun directoryOf(move: LedgerMove): File = File(movedAsideDirectory, move.directoryName)

    /**
     * 刪除移開的紀錄，失敗時記錄下來
     *
     * @return 紀錄已經不在時為 `true`
     */
    private suspend fun deleteMoveRecord(): Boolean {
        val isDeleted = withContext(ioDispatcher) { moveRecord.delete() }
        if (!isDeleted) logWarning("沒有刪除移開帳本的紀錄")
        return isDeleted
    }

    /**
     * 以目前的時間為移開的帳本命名
     *
     * @return UTC 時間，長度固定，字母順序就是先後；已經有同名的目錄時加上編號
     */
    private fun makeDirectoryName(): String {
        val now = Instant.ofEpochMilli(clock.now().toEpochMilliseconds())
        val name = DIRECTORY_NAME_FORMAT.format(now)
        return generateSequence(1) { it + 1 }
            .map { if (it == 1) name else "$name-$it" }
            .first { !File(movedAsideDirectory, it).exists() }
    }

    /**
     * 帳本不能使用，同時記下原因與例外的型別
     *
     * @param reason 原因
     * @param hasFailedResolution 上一次選的處置是否沒有做完
     * @param hasUnfinishedMove 是否已經確認移開，但帳本還在原本的位置
     * @param cause 造成失敗的例外；沒有時為 `null`
     * @return 帶有可選處置的結果，先列出不會改變帳本的處置
     */
    private fun needsResolution(
        reason: LedgerFailure.Reason,
        hasFailedResolution: Boolean = false,
        hasUnfinishedMove: Boolean = false,
        cause: Throwable? = null,
    ): LaunchReadiness {
        // 只記型別：例外的訊息可能帶有檔案路徑或帳本的內容
        val exceptionType = cause?.let { "，${it::class.java.simpleName}" }.orEmpty()
        logWarning("帳本不能使用：${reason.name}$exceptionType")
        val resolutions = when (reason) {
            // 檔案可能是好的；一直打不開時仍可以移開
            LedgerFailure.Reason.UNREADABLE -> listOf(retryOption, moveAsideOption)
            LedgerFailure.Reason.NEWER_SCHEMA, LedgerFailure.Reason.DAMAGED -> listOf(moveAsideOption)
            // 沒有帳本可以移開
            LedgerFailure.Reason.NOT_CREATED -> listOf(retryOption)
        }
        return LaunchReadiness.NeedsResolution(
            resolutions = resolutions,
            explanation = LedgerFailure(reason, hasUnfinishedMove).encode(),
            hasFailedResolution = hasFailedResolution,
            offersMigrationStatus = false,
            hidesContentWhileLocked = false,
        )
    }

    /** 固定的結果與格式 */
    private companion object {

        /** 帳本可以使用；Android 沒有舊版資料 */
        val dataAvailable = LaunchReadiness.DataAvailable(LegacyDataState.ABSENT)

        /** 移開帳本；之後從空白帳本開始，所以要確認與解鎖 */
        val moveAsideOption =
            LaunchResolutionOption(LedgerResolution.MOVE_ASIDE.code, needsConfirmation = true, needsUnlock = true)

        /** 再試一次，不會改變帳本 */
        val retryOption =
            LaunchResolutionOption(LedgerResolution.RETRY.code, needsConfirmation = false, needsUnlock = false)

        /** 移開的帳本的目錄名稱，和 iOS 的格式相同，例如 `20261224T093015123Z` */
        val DIRECTORY_NAME_FORMAT: DateTimeFormatter =
            DateTimeFormatter.ofPattern("uuuuMMdd'T'HHmmssSSS'Z'", Locale.ROOT).withZone(ZoneOffset.UTC)
    }
}
