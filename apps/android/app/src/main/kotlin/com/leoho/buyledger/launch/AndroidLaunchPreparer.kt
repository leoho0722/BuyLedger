package com.leoho.buyledger.launch

import com.leoho.buyledger.shared.capabilities.AppLaunchPreparer
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LaunchReadinessEmitter
import com.leoho.buyledger.shared.capabilities.LaunchResolutionOption
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.data.LaunchFailure
import com.leoho.buyledger.shared.data.LaunchFailureReason
import com.leoho.buyledger.shared.data.LaunchLedger
import com.leoho.buyledger.shared.data.LaunchLedgerResult
import com.leoho.buyledger.shared.data.LaunchResolution
import com.leoho.buyledger.shared.data.MoveLedgerAsideResult
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.onEach
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.io.IOException
import java.time.Instant
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.time.Clock

/**
 * Android 的啟動準備：開啟並檢查帳本，不能使用時由使用者決定要不要移開
 *
 * 只由 App 層級的 Store 呼叫，兩個函式都在主執行緒，不會同時執行
 *
 * @property ledger 對共用資料庫做的事
 * @property moveRecord 還沒做完的移開
 * @property interruptionCounter 連續幾次在開啟帳本的途中結束
 * @property openedRecord 這台裝置有沒有開啟過帳本
 * @property movedAsideDirectory 放被移開的帳本的目錄，每一份是一個以時間命名的子目錄
 * @property clock 子目錄名稱的時間
 * @property ioDispatcher 讀寫紀錄檔的派送器
 * @property logWarning 記錄帳本不能使用與紀錄檔的失敗，內容不含路徑、使用者的資料與例外的訊息
 */
class AndroidLaunchPreparer(
    private val ledger: LaunchLedger,
    private val moveRecord: LedgerMoveRecord,
    private val interruptionCounter: LaunchInterruptionCounter,
    private val openedRecord: LedgerOpenedRecord,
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
    override suspend fun prepare(emitter: LaunchReadinessEmitter) {
        coroutineScope {
            launch { readiness.value = openOrFinishMove() }
            readiness.onEach { emitter.emit(it) }.first { it is LaunchReadiness.DataAvailable }
        }
    }

    /**
     * 執行使用者選的處置，結果由 [prepare] 送出
     *
     * @param resolutionCode [LaunchResolution.code]
     * @param explanation 使用者做選擇時的原因；和目前的不同時不執行
     */
    override suspend fun resolve(resolutionCode: String, explanation: String) {
        val current = readiness.value as? LaunchReadiness.NeedsResolution ?: return
        val isOffered = current.resolutions.any { it.code == resolutionCode }
        if (current.explanation != explanation || !isOffered) return
        readiness.value = LaunchReadiness.Preparing(isUpdatingData = true)
        readiness.value = when (resolutionCode) {
            LaunchResolution.MOVE_ASIDE.code -> moveAside(current)
            LaunchResolution.START_EMPTY.code -> startEmpty(current)
            else -> retry(current)
        }
    }

    /**
     * 接著做完上次中斷的移開，或開啟帳本；連續多次在途中結束時不開啟
     *
     * @return 帳本可以使用，或不能使用的原因
     */
    private suspend fun openOrFinishMove(): LaunchReadiness {
        val unfinishedMove = findUnfinishedMove()
        return when {
            // 使用者已經決定移開，做完之前不再開啟原本的帳本，也不受中斷次數影響
            unfinishedMove != null -> finishMove(unfinishedMove)

            // 沒有帳本時不擋，否則會要求移開不存在的帳本
            hasReachedInterruptionLimit() && hasDatabaseFile() ->
                needsResolution(LaunchFailureReason.OPENING_INTERRUPTED)

            else -> openLedger()
        }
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
            else -> if (cancelMove()) openLedger() else current
        }
        val hasSameReason = result is LaunchReadiness.NeedsResolution &&
            decodeFailure(result).reason == decodeFailure(current).reason
        return if (hasSameReason) result.copy(hasFailedResolution = true) else result
    }

    /**
     * 記下這次開啟，再開啟並檢查帳本；有結果之後才歸零，所以升級、檢查與清理照片的途中結束都算中斷
     *
     * @return 帳本可以使用，或不能使用的原因
     */
    private suspend fun openLedger(): LaunchReadiness {
        // 沒有帳本可以開啟時不算
        if (hasDatabaseFile()) recordOpening()
        return openAndCleanUp().also { resetInterruptions() }
    }

    /**
     * 開啟並檢查既有的帳本，通過後清理照片；第一次啟動，或使用者同意從空白開始時建立
     *
     * @return 帳本可以使用，或不能使用的原因；不能使用時不建立也不修改任何檔案
     */
    private suspend fun openAndCleanUp(): LaunchReadiness = when (val opened = ledger.openAndCheck()) {
        LaunchLedgerResult.Usable -> {
            ledger.cleanUpPhotos()
            makeUsable()
        }

        LaunchLedgerResult.Missing ->
            if (hasOpenedBefore()) needsResolution(LaunchFailureReason.MISSING) else createLedger()

        is LaunchLedgerResult.Failed -> needsResolution(opened.reason, errorType = opened.errorType)
    }

    /**
     * 建立空的帳本
     *
     * @return 帳本可以使用，或建立不出來
     */
    private suspend fun createLedger(): LaunchReadiness = when (val created = ledger.create()) {
        LaunchLedgerResult.Usable -> makeUsable()
        LaunchLedgerResult.Missing -> needsResolution(LaunchFailureReason.NOT_CREATED)
        is LaunchLedgerResult.Failed -> needsResolution(created.reason, errorType = created.errorType)
    }

    /**
     * 記下已經開啟過帳本，再回報可以使用；寫不進去時照常使用
     *
     * @return 帳本可以使用
     */
    private suspend fun makeUsable(): LaunchReadiness {
        recordOpened()
        return dataAvailable
    }

    /**
     * 帳本不見時，記下使用者同意從空白帳本開始，再建立它
     *
     * 不記移開的目標：沒有帳本可以移開，而且紀錄刪不掉時，下次啟動會移走新的帳本
     *
     * @param current 使用者做選擇時的結果，記不下來時再回報一次
     * @return 帳本可以使用，或沒有做完
     */
    private suspend fun startEmpty(current: LaunchReadiness.NeedsResolution): LaunchReadiness =
        if (deleteOpenedRecord()) openLedger() else current.copy(hasFailedResolution = true)

    /**
     * 記下目標與原因，再移開帳本；上一次沒有做完時沿用同一個目標
     *
     * @param current 使用者做選擇時的結果，記不下來時再回報一次
     * @return 帳本可以使用，或沒有做完
     */
    private suspend fun moveAside(current: LaunchReadiness.NeedsResolution): LaunchReadiness {
        val move = findUnfinishedMove() ?: withContext(ioDispatcher) {
            try {
                LedgerMove(makeDirectoryName(), decodeFailure(current).reason).also(moveRecord::write)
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
     * 先刪除開啟過帳本的紀錄，之後沒有建立完成時才會接著建立，不說成帳本遺失；刪不掉時不移開
     *
     * @param move 目標與移開之前的原因
     * @return 帳本可以使用，或沒有做完
     */
    private suspend fun finishMove(move: LedgerMove): LaunchReadiness {
        if (!deleteOpenedRecord()) return makeUnfinishedMove(move)
        return when (ledger.moveAside(directoryOf(move).path)) {
            MoveLedgerAsideResult.MOVED -> {
                // 先歸零：紀錄刪除之後才結束的話，新的帳本會被當成一直中斷的那一份
                resetInterruptions()
                // 刪不掉時，下次啟動會看出已經做完
                deleteMoveRecord()
                openLedger()
            }

            MoveLedgerAsideResult.DIRECTORY_NOT_MOVED -> makeUnfinishedMove(move)

            MoveLedgerAsideResult.DATABASE_NOT_CREATED ->
                needsResolution(LaunchFailureReason.NOT_CREATED, hasFailedResolution = true)
        }
    }

    /**
     * 帳本還在原本的位置，下次啟動會接著移開
     *
     * @param move 還沒做完的移開
     * @return 移開之前的原因，標記為沒有做完
     */
    private fun makeUnfinishedMove(move: LedgerMove): LaunchReadiness =
        needsResolution(move.reason, hasFailedResolution = true, hasUnfinishedMove = true)

    /**
     * 取消還沒開始的移開，同時撤回使用者對空白帳本的同意
     *
     * @return 移開的紀錄已經不在時為 `true`；不是的時候不可以開啟帳本，否則下次啟動會移走它
     */
    private suspend fun cancelMove(): Boolean {
        // 先恢復開啟過帳本的紀錄：中途結束時移開仍在，只會接著移開；順序相反則會忘記帳本存在過
        recordOpened()
        return deleteMoveRecord()
    }

    /**
     * 尋找還沒做完的移開；其實已經做完，只是紀錄沒有刪掉時，刪除紀錄
     *
     * @return 還沒做完的移開；沒有紀錄或已經做完時為 `null`
     */
    private suspend fun findUnfinishedMove(): LedgerMove? {
        val move = withContext(ioDispatcher) { moveRecord.read() } ?: return null
        // 移開之前一定已經刪除開啟過的紀錄，所以它又出現時，新的帳本已經使用過，不可以再建立一次
        val isFinished = isMoved(move) && (hasDatabaseFile() || hasOpenedBefore())
        if (!isFinished) return move
        resetInterruptions()
        // 刪不掉也不影響開啟：目標與新的帳本都在，之後每次啟動都是同樣的結果，再次移開時會換成新的紀錄
        deleteMoveRecord()
        return null
    }

    /**
     * 帳本的資料庫檔案在不在原本的位置
     *
     * @return 檔案存在時為 `true`
     */
    private suspend fun hasDatabaseFile(): Boolean = withContext(ioDispatcher) { ledger.hasDatabaseFile() }

    /**
     * 這台裝置有沒有開啟過帳本
     *
     * @return 開啟過，而且使用者沒有同意從空白帳本開始時為 `true`
     */
    private suspend fun hasOpenedBefore(): Boolean = withContext(ioDispatcher) { openedRecord.exists() }

    /** 記下已經開啟過帳本，失敗時只留下記錄 */
    private suspend fun recordOpened() = withContext(ioDispatcher) {
        try {
            openedRecord.write()
        } catch (exception: IOException) {
            logWarning("沒有記下開啟過帳本：${exception::class.java.simpleName}")
        }
    }

    /**
     * 刪除開啟過帳本的紀錄，代表使用者同意建立空的帳本；失敗時記錄下來
     *
     * @return 紀錄已經不在時為 `true`
     */
    private suspend fun deleteOpenedRecord(): Boolean {
        val isDeleted = withContext(ioDispatcher) { openedRecord.delete() }
        if (!isDeleted) logWarning("沒有刪除開啟過帳本的紀錄")
        return isDeleted
    }

    /**
     * 是不是連續太多次在開啟帳本的途中結束
     *
     * @return 達到上限時為 `true`
     */
    private suspend fun hasReachedInterruptionLimit(): Boolean =
        withContext(ioDispatcher) { interruptionCounter.read() } >= LaunchFailureReason.MAX_INTERRUPTIONS

    /** 開啟帳本之前記下一次，有結果之前行程就結束時才會留下；寫不進去時照常開啟 */
    private suspend fun recordOpening() = withContext(ioDispatcher) {
        try {
            interruptionCounter.increment()
        } catch (exception: IOException) {
            logWarning("沒有記下開啟帳本的次數：${exception::class.java.simpleName}")
        }
    }

    /** 次數歸零；失敗時最多讓使用者多按一次再試一次 */
    private suspend fun resetInterruptions() {
        val isReset = withContext(ioDispatcher) { interruptionCounter.reset() }
        if (!isReset) logWarning("沒有清除開啟帳本的次數")
    }

    /**
     * 帳本是不是已經離開原本的位置
     *
     * @param move 記下的移開
     * @return 目標目錄存在時為 `true`
     */
    private suspend fun isMoved(move: LedgerMove): Boolean = withContext(ioDispatcher) { directoryOf(move).exists() }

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
        val name = directoryNameFormat.format(now)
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
     * @param errorType 造成失敗的例外的型別名稱；沒有時為 `null`
     * @return 帶有可選處置的結果，先列出不會改變帳本的處置
     */
    private fun needsResolution(
        reason: LaunchFailureReason,
        hasFailedResolution: Boolean = false,
        hasUnfinishedMove: Boolean = false,
        errorType: String? = null,
    ): LaunchReadiness {
        logWarning("帳本不能使用：${listOfNotNull(reason.name, errorType).joinToString("，")}")
        return LaunchReadiness.NeedsResolution(
            resolutions = reason.choices.map { (resolution) ->
                LaunchResolutionOption(
                    code = resolution.code,
                    needsConfirmation = resolution.startsEmptyLedger,
                    needsUnlock = resolution.startsEmptyLedger,
                )
            },
            explanation = LaunchFailure(reason, hasUnfinishedMove).encode(),
            hasFailedResolution = hasFailedResolution,
            offersMigrationStatus = false,
            hidesContentWhileLocked = false,
        )
    }

    /**
     * 取出帳本不能使用的原因
     *
     * @param readiness 由 [needsResolution] 產生的結果
     * @return 原因與是否有還沒做完的移開
     */
    private fun decodeFailure(readiness: LaunchReadiness.NeedsResolution): LaunchFailure =
        checkNotNull(LaunchFailure.decode(readiness.explanation)) { "不是啟動準備寫入的原因" }

    /** 固定的結果與格式 */
    private companion object {

        /** 帳本可以使用；Android 沒有舊版資料 */
        val dataAvailable = LaunchReadiness.DataAvailable(LegacyDataState.ABSENT)

        /** 移開的帳本的目錄名稱，和 iOS 的格式相同，例如 `20261224T093015123Z` */
        val directoryNameFormat: DateTimeFormatter =
            DateTimeFormatter.ofPattern("uuuuMMdd'T'HHmmssSSS'Z'", Locale.ROOT).withZone(ZoneOffset.UTC)
    }
}
