package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.callPlatform
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.conflate
import kotlinx.coroutines.flow.dropWhile
import kotlinx.coroutines.flow.emitAll
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.shareIn
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.flow.updateAndGet

/**
 * 一種帳本查詢的熱來源：一次讀取分送所有訂閱者，帳本內容改變或要求重試之後重新讀取
 *
 * 讀取進行中的多次變更合併成下一次讀取。訂閱者都離開時停止讀取並丟掉保留的結果
 *
 * @param T 查詢讀到的內容型別
 * @param scope 讀取執行的範圍；取消之後不再讀取
 * @property changes 帳本內容的變更序號
 * @property isComplete 讀到的內容是否完整；部分失敗的內容仍會送給訂閱者，但 [reloadAfterFailure] 會再讀一次
 * @property load 讀取一次；丟出例外時結果是 [PersistenceFailure.FetchFailed]
 */
public class LedgerQuery<T : Any>(
    private val changes: LedgerChanges,
    scope: CoroutineScope,
    private val isComplete: (T) -> Boolean = { true },
    private val load: suspend () -> PersistenceResult<T>,
) : LedgerQuerySource<T> {

    /** 要求重試的次數，增加時重新讀取 */
    private val reloads = MutableStateFlow(0L)

    /** 所有訂閱者共用的讀取 */
    private val reads: SharedFlow<LedgerQueryResult<T>> = combine(changes.sequence, reloads) { _, _ -> }
        .conflate()
        .map { read() }
        // 來不及處理的訂閱者只留最新一份，不堆積過時的完整清單
        .conflate()
        .shareIn(scope, SharingStarted.WhileSubscribed(replayExpirationMillis = 0), replay = 1)

    /** 目前這一批訂閱者 */
    private val audience = MutableStateFlow(Audience(size = 0, oldestSequence = 0L))

    /**
     * 每個訂閱者收到的讀取結果
     *
     * 最後一個訂閱者離開時，保留的結果要等進行中的讀取結束才丟得掉，所以之後加入的一批訂閱者要略過它。
     * 其他人訂閱中時加入的訂閱者立刻收到最新的結果；最新的是讀取失敗時略過它，改為再讀一次
     */
    override val results: Flow<LedgerQueryResult<T>> = flow {
        val oldestSequence = audience.updateAndGet { join(it) }.oldestSequence
        val staleFailure = reads.replayCache.lastOrNull()?.takeIf { it.content is PersistenceResult.Failure }
        try {
            if (staleFailure != null) reload()
            emitAll(reads.dropWhile { it.changeSequence < oldestSequence || it === staleFailure })
        } finally {
            audience.update { it.copy(size = it.size - 1) }
        }
    }

    /** 讓共用的讀取再讀一次；沒有訂閱者時不讀取 */
    override fun reload() {
        reloads.update { it + 1 }
    }

    /** 最近一次讀取失敗或內容不完整時再讀一次；還沒有結果或沒有訂閱者時不讀取 */
    override fun reloadAfterFailure() {
        val needsReload = when (val content = reads.replayCache.lastOrNull()?.content) {
            null -> false
            is PersistenceResult.Failure -> true
            is PersistenceResult.Success -> !isComplete(content.value)
        }
        if (needsReload) reload()
    }

    /**
     * 讀取一次
     *
     * 變更序號在讀取之前取得，讀取途中的變更才會讓這份結果看得出過時
     *
     * @return 帶有讀取之前的序號的結果
     * @throws CancellationException 共用的讀取被取消時
     */
    private suspend fun read(): LedgerQueryResult<T> {
        // 訂閱者都離開之後，不再讀取合併在緩衝裡的變更
        currentCoroutineContext().ensureActive()
        val sequence = changes.sequence.value
        val content = callPlatform<PersistenceResult<T>>(
            onFailure = { PersistenceResult.Failure(PersistenceFailure.FetchFailed(it)) },
        ) { load() }
        return LedgerQueryResult(sequence, content)
    }

    /**
     * 加入一個訂閱者
     *
     * @param current 加入之前的訂閱者
     * @return 加入之後的訂閱者；原本沒有人訂閱時是新的一批，從目前的序號開始
     */
    private fun join(current: Audience): Audience = if (current.size == 0) {
        Audience(size = 1, oldestSequence = changes.sequence.value)
    } else {
        current.copy(size = current.size + 1)
    }

    /**
     * 一批訂閱者，從第一個加入到全部離開
     *
     * @property size 訂閱者數
     * @property oldestSequence 這一批可以收到的最舊序號，也就是第一個加入時的序號
     */
    private data class Audience(val size: Int, val oldestSequence: Long)
}
