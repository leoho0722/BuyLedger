@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation

import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope

/**
 * 測試用的狀態
 *
 * @property processed reducer 依序處理過的意圖
 */
internal data class TestState(val processed: List<String> = emptyList())

/** 測試用的識別鍵 */
internal enum class TestKey : EffectKey {

    /** 讀取 */
    LOAD,

    /** 儲存 */
    SAVE,
}

/**
 * 把收到的意圖依序記在狀態裡，輸出與副作用由測試依意圖決定
 *
 * @property outputs 一個意圖要送出的輸出
 * @property effects 一個意圖要啟動或取消的副作用
 */
internal class TestReducer(
    private val outputs: (String) -> List<String> = { emptyList() },
    private val effects: (String) -> List<Effect<String>> = { emptyList() },
) : Reducer<TestState, String, String> {

    /**
     * 還沒處理任何意圖的狀態
     *
     * @return 空的狀態
     */
    override fun initialState(): TestState = TestState()

    /**
     * 記下意圖，並取得測試指定的副作用與輸出
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 多了這個意圖的狀態、副作用與輸出
     */
    override fun reduce(state: TestState, intent: String): Next<TestState, String, String> = Next(
        state = TestState(state.processed + intent),
        effects = effects(intent),
        outputs = outputs(intent),
    )
}

/** 只記錄收到的錯誤 */
internal class RecordingFaultReporter : StoreFaultReporter {

    /**
     * 一次回報
     *
     * @property kind 錯誤的種類
     * @property detail 回報的內容
     */
    data class Fault(val kind: StoreFaultKind, val detail: String)

    /** 依回報順序排列、還沒被取走的錯誤 */
    val faults = ArrayDeque<Fault>()

    /**
     * 記下一次回報
     *
     * @param kind 錯誤的種類
     * @param detail 回報的內容
     */
    override fun report(kind: StoreFaultKind, detail: String) {
        faults.add(Fault(kind, detail))
    }
}

/**
 * 建立派送器排在測試排程器上的執行環境
 *
 * @param reporter 記錄錯誤的物件
 * @param isMainThread 目前是否在主執行緒；回傳 `false` 可以模擬其他執行緒
 * @param computeDispatcher 執行費時計算的派送器；傳入 [HeldDispatcher] 可以讓計算停在完成之前
 * @return 新的 [StoreRuntime]
 */
internal fun TestScope.makeTestRuntime(
    reporter: StoreFaultReporter = RecordingFaultReporter(),
    isMainThread: () -> Boolean = { true },
    computeDispatcher: CoroutineDispatcher = StandardTestDispatcher(testScheduler),
): StoreRuntime = StoreRuntime(
    mainDispatcher = StandardTestDispatcher(testScheduler),
    computeDispatcher = computeDispatcher,
    isMainThread = isMainThread,
    faultReporter = reporter,
)

/**
 * 執行全部暫停中的計算，並處理它們回報的意圖
 *
 * @param computeDispatcher 暫停計算的派送器
 */
internal fun TestScope.finishHeldComputations(computeDispatcher: HeldDispatcher) {
    computeDispatcher.runNewestFirst()
    testScheduler.runCurrent()
}

/**
 * 建立回報字串意圖的 [Effect.Run]
 *
 * @param key 副作用的鍵
 * @param cancelInFlight 啟動前是否取消同鍵的副作用
 * @param failureIntent 失敗時要處理的意圖
 * @param work 要執行的工作
 * @return 新的副作用
 */
internal fun runEffect(
    key: TestKey,
    cancelInFlight: Boolean = false,
    failureIntent: String? = null,
    work: suspend EffectScope<String>.() -> Unit,
): Effect.Run<String> = Effect.Run(key, cancelInFlight, failureIntent, work)

/**
 * 建立回報字串意圖的 [Effect.Commit]，鍵是 [TestKey.SAVE]，未預期的例外回報 `SAVE failed`
 *
 * @param lateFailure 關閉後才失敗時要不要告知使用者
 * @param work 要執行的寫入
 * @return 新的寫入副作用
 */
internal fun commitEffect(
    lateFailure: LateFailureNotice = LateFailureNotice.TELL_USER,
    work: suspend ComputeScope.() -> CommitResult<String>,
): Effect.Commit<String> = Effect.Commit(TestKey.SAVE, failureIntent = "SAVE failed", lateFailure, work)
