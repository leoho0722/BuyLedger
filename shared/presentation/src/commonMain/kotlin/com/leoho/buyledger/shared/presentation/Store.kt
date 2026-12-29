package com.leoho.buyledger.shared.presentation

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.job
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * 一個畫面的狀態：依序處理意圖、執行副作用，並把輸出保留到被取走
 *
 * [send]、[takeOutputs] 與 [close] 在主執行緒呼叫，其他執行緒呼叫時回報錯誤
 *
 * @param S 狀態的型別
 * @param I 意圖的型別
 * @param O 輸出的型別
 * @property reducer 由意圖算出新狀態、副作用與輸出
 * @property runtime 派送器、寫入副作用的執行與錯誤回報
 */
public class Store<S : Any, I : Any, O : Any>(
    private val reducer: Reducer<S, I, O>,
    private val runtime: StoreRuntime,
) {

    /** 執行 [Effect.Run] 與改到主執行緒的呼叫，[close] 時取消 */
    private val scope = CoroutineScope(SupervisorJob() + runtime.mainDispatcher)

    /** [state] 的儲存位置 */
    private val mutableState = MutableStateFlow(reducer.initialState())

    /** [outputSequence] 的儲存位置 */
    private val mutableOutputSequence = MutableStateFlow(0L)

    /** 已經收下、還沒處理的意圖 */
    private val pendingIntents = ArrayDeque<I>()

    /** 還沒取走的輸出 */
    private val outputs = mutableListOf<O>()

    /** 每個鍵還在執行的 [Effect.Run] */
    private val runningJobs = mutableMapOf<EffectKey, MutableList<Job>>()

    /** 還沒結束的 [Effect.Commit] 的鍵 */
    private val runningCommits = mutableListOf<EffectKey>()

    /** 是否正在處理意圖；期間收下的意圖只排入佇列 */
    private var isProcessing = false

    /** 是否已經關閉 */
    private var isClosed = false

    /** 目前的狀態；關閉後停在最後的值，串流不會結束 */
    public val state: StateFlow<S> = mutableState.asStateFlow()

    /** 送出過的輸出總數，只用來通知有輸出可取；串流不會結束 */
    public val outputSequence: StateFlow<Long> = mutableOutputSequence.asStateFlow()

    /** 還在執行的 [Effect.Run] 的鍵，同一個鍵執行幾份就出現幾次，供測試確認 */
    internal val runningEffectKeys: List<EffectKey>
        get() = runningJobs.flatMap { (key, jobs) -> jobs.map { key } }

    /** 還沒結束的 [Effect.Commit] 的鍵，供測試確認 */
    internal val runningCommitKeys: List<EffectKey>
        get() = runningCommits.toList()

    /** 是否還有沒結束的工作，包含取消後還沒返回的，供測試確認 */
    internal val hasUnfinishedEffects: Boolean
        get() = scope.coroutineContext.job.children
            .any()

    /**
     * 處理一個意圖；正在處理時排入佇列，最外層的呼叫返回前處理完。關閉後沒有作用
     *
     * 副作用在返回之後才開始。從其他執行緒呼叫時改在主執行緒處理
     *
     * @param intent 要處理的意圖
     */
    public fun send(intent: I) {
        if (!isOnMainThread("send")) {
            scope.launch { send(intent) }
            return
        }
        if (isClosed) return
        pendingIntents.add(intent)
        if (isProcessing) return
        isProcessing = true
        try {
            while (true) {
                val next = pendingIntents.removeFirstOrNull() ?: break
                process(next)
            }
        } finally {
            isProcessing = false
        }
    }

    /**
     * 取走等待中的輸出
     *
     * @return 依送出順序排列的輸出，取走後不再回傳；從其他執行緒呼叫時是空清單，輸出保留
     */
    public fun takeOutputs(): List<O> {
        if (!isOnMainThread("takeOutputs")) return emptyList()
        return outputs.toList().also { outputs.clear() }
    }

    /**
     * 取消 [Effect.Run]，丟棄還沒取走的輸出；可以重複呼叫
     *
     * [Effect.Commit] 不受影響。處理途中關閉時，已經排入佇列的意圖仍會處理完。從其他執行緒呼叫時改在主執行緒關閉
     */
    public fun close() {
        if (!isOnMainThread("close")) {
            scope.launch { close() }
            return
        }
        isClosed = true
        scope.cancel()
        outputs.clear()
        runningJobs.clear()
    }

    /**
     * 執行一次 reducer，依序發佈狀態與輸出，再取消或啟動副作用
     *
     * @param intent 要處理的意圖
     */
    private fun process(intent: I) {
        val next = try {
            reducer.reduce(mutableState.value, intent)
        } catch (exception: Exception) {
            report(StoreFaultKind.REDUCER_FAILED, "${exception::class.simpleName}")
            return
        }
        mutableState.value = next.state
        // 狀態的觀察者可能在發佈當下就關閉了這個 Store
        if (!isClosed && next.outputs.isNotEmpty()) {
            outputs.addAll(next.outputs)
            mutableOutputSequence.value += next.outputs.size
        }
        // 處理到一半被關閉時，只有寫入仍要啟動
        for (effect in next.effects) {
            when (effect) {
                is Effect.Commit -> start(effect)
                is Effect.Cancel -> cancelRunning(effect.key)
                is Effect.Run -> if (!isClosed) start(effect)
            }
        }
    }

    /**
     * 啟動一個不寫入資料的副作用
     *
     * @param effect 要啟動的副作用
     */
    private fun start(effect: Effect.Run<I>) {
        if (effect.cancelInFlight) cancelRunning(effect.key)
        // 主派送器一定排隊，工作開始前已經登記完成
        runningJobs.getOrPut(effect.key) { mutableListOf() }.add(scope.launch { perform(effect) })
    }

    /**
     * 啟動一個寫入副作用
     *
     * @param effect 要啟動的寫入
     */
    private fun start(effect: Effect.Commit<I>) {
        runningCommits.add(effect.key)
        runtime.commitScope.launch { perform(effect) }
    }

    /**
     * 取消同鍵的全部 [Effect.Run]，不等它們結束
     *
     * @param key 要取消的鍵
     */
    private fun cancelRunning(key: EffectKey) {
        runningJobs.remove(key)?.forEach { it.cancel() }
    }

    /**
     * 執行 [Effect.Run]，未預期的例外轉成錯誤回報與失敗意圖
     *
     * @param effect 要執行的副作用
     */
    private suspend fun perform(effect: Effect.Run<I>) {
        val job = currentCoroutineContext().job
        try {
            effect.work(Emitter(effect.key, job))
        } catch (exception: Exception) {
            // 自己被取消時照常結束；沒有被取消卻收到取消例外 (Swift 拋出、逾時) 算失敗
            job.ensureActive()
            report(StoreFaultKind.EFFECT_FAILED, "${effect.key.logName}，${exception::class.simpleName}")
            effect.failureIntent?.let(::send)
        } finally {
            runningJobs[effect.key]?.remove(job)
        }
    }

    /**
     * 執行 [Effect.Commit] 並處理結果；關閉後的失敗記錄下來，使用者要求的寫入另外計數
     *
     * @param effect 要執行的寫入
     */
    private suspend fun perform(effect: Effect.Commit<I>) {
        val result = try {
            effect.work(Computer())
        } catch (exception: Exception) {
            // 寫入的 scope 不會取消，所以取消例外也算失敗
            if (!isClosed) report(StoreFaultKind.EFFECT_FAILED, "${effect.key.logName}，${exception::class.simpleName}")
            CommitResult.Failed(effect.failureIntent, "${exception::class.simpleName}")
        }
        runningCommits.remove(effect.key)
        when {
            !isClosed -> send(result.intent)

            result is CommitResult.Failed -> {
                report(StoreFaultKind.LATE_COMMIT_FAILED, "${effect.key.logName}，${result.code}")
                if (effect.lateFailure == LateFailureNotice.TELL_USER) runtime.addLateFailure()
            }
        }
    }

    /**
     * 確認目前在主執行緒，不在時回報錯誤
     *
     * @param function 呼叫端的函式名稱
     * @return 在主執行緒時為 `true`
     */
    private fun isOnMainThread(function: String): Boolean {
        if (runtime.isMainThread()) return true
        report(StoreFaultKind.OFF_MAIN_THREAD, function)
        return false
    }

    /**
     * 回報一個錯誤，開頭加上 reducer 的類別名稱
     *
     * @param kind 錯誤的種類
     * @param detail 函式名稱、識別鍵或失敗的種類；不可含例外的訊息與使用者資料
     */
    private fun report(kind: StoreFaultKind, detail: String) {
        runtime.faultReporter.report(kind, "${reducer::class.simpleName}：$detail")
    }

    /** 寫入副作用的執行環境 */
    private inner class Computer : ComputeScope {

        /**
         * 以計算用的派送器執行 [block]
         *
         * @param T 結果的型別
         * @param block 費時的計算
         * @return [block] 的結果
         */
        override suspend fun <T> compute(block: suspend () -> T): T = runtime.compute(block)
    }

    /**
     * [Effect.Run] 的執行環境
     *
     * @property key 這個副作用的鍵
     * @property job 執行這個副作用的工作，取消後它回報的意圖一律丟棄
     */
    private inner class Emitter(private val key: EffectKey, private val job: Job) : EffectScope<I> {

        /**
         * 以計算用的派送器執行 [block]
         *
         * @param T 結果的型別
         * @param block 費時的計算
         * @return [block] 的結果
         */
        override suspend fun <T> compute(block: suspend () -> T): T = runtime.compute(block)

        /**
         * 回到主執行緒處理 [intent]
         *
         * @param intent 副作用回報的意圖
         * @throws CancellationException 副作用已經取消時
         */
        override suspend fun emit(intent: I) {
            withContext(runtime.mainDispatcher) { if (job.isActive) send(intent) }
            // 處理這個意圖可能取消了自己；看副作用的 job，在 NonCancellable 內呼叫時也會停止
            job.ensureActive()
        }

        /**
         * 記錄一次讀取失敗
         *
         * @param code 失敗的種類
         */
        override fun reportLoadFailure(code: String) {
            if (job.isActive) report(StoreFaultKind.LOAD_FAILED, "${key.logName}，$code")
        }
    }
}
