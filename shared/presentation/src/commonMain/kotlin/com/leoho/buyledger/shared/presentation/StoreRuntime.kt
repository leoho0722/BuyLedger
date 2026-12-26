package com.leoho.buyledger.shared.presentation

import kotlin.coroutines.EmptyCoroutineContext
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.job
import kotlinx.coroutines.joinAll
import kotlinx.coroutines.withContext

/** [Store] 回報給平台的錯誤種類 */
public enum class StoreFaultKind {

    /** `send`、`takeOutputs` 或 `close` 不是在主執行緒呼叫 */
    OFF_MAIN_THREAD,

    /** reducer 丟出例外，狀態保持不變 */
    REDUCER_FAILED,

    /** 副作用丟出自己沒有處理的例外 */
    EFFECT_FAILED,

    /** [Store] 關閉後寫入失敗，畫面不會知道；不是程式寫錯 */
    LATE_COMMIT_FAILED,

    /** 讀取資料失敗，畫面已經有內容時看不出來；不是程式寫錯 */
    LOAD_FAILED,
}

/** 記錄 [Store] 的錯誤，由平台實作 */
public interface StoreFaultReporter {

    /**
     * 記錄一個錯誤
     *
     * 可能在任何執行緒呼叫，實作不可等待
     *
     * @param kind 錯誤的種類
     * @param detail reducer 的類別名稱，加上函式名稱、識別鍵或失敗的種類；不含使用者資料
     */
    public fun report(kind: StoreFaultKind, detail: String)
}

/**
 * 所有 [Store] 共用的執行環境
 *
 * @property mainDispatcher 主執行緒的派送器；一定要先排隊再執行，不可使用 `immediate`
 * @property computeDispatcher 執行費時計算的派送器
 * @property isMainThread 目前是否在主執行緒
 * @property faultReporter 記錄錯誤的物件
 * @throws IllegalArgumentException [mainDispatcher] 不排隊就直接執行時
 */
public class StoreRuntime(
    internal val mainDispatcher: CoroutineDispatcher,
    private val computeDispatcher: CoroutineDispatcher,
    internal val isMainThread: () -> Boolean,
    internal val faultReporter: StoreFaultReporter,
) {

    /** 只執行 [Effect.Commit]；壽命和這個物件相同，從不取消 */
    internal val commitScope = CoroutineScope(SupervisorJob() + mainDispatcher)

    init {
        require(mainDispatcher.isDispatchNeeded(EmptyCoroutineContext)) {
            "mainDispatcher 會直接執行，副作用會在 send 返回前回報"
        }
    }

    /**
     * 等到所有寫入副作用結束，包含它們的結果接著啟動的寫入
     *
     * @throws CancellationException 呼叫端被取消時；寫入照常進行
     */
    public suspend fun waitForCommits() {
        while (true) {
            val commits = commitScope.coroutineContext.job.children.toList()
            if (commits.isEmpty()) return
            commits.joinAll()
        }
    }

    /**
     * 以計算用的派送器執行 [block]
     *
     * @param T 結果的型別
     * @param block 費時的計算
     * @return [block] 的結果
     */
    internal suspend fun <T> compute(block: suspend () -> T): T = withContext(computeDispatcher) { block() }
}
