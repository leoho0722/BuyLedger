@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation

import com.leoho.buyledger.shared.presentation.RecordingFaultReporter.Fault
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.Job
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.Runnable
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import kotlin.coroutines.Continuation
import kotlin.coroutines.CoroutineContext
import kotlin.coroutines.resume
import kotlin.coroutines.suspendCoroutine
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試 [Store] 處理意圖、副作用、寫入、輸出、關閉與錯誤回報的規則 */
class StoreTest {

    // spectra-scenario: shared-presentation-store / Reading the state right after sending
    /** 驗證初始狀態在建立時就有，`send` 返回時狀態已經反映送出的意圖 */
    @Test
    fun send_在主執行緒_返回時狀態已更新() = runTest {
        // Given
        val store = Store(TestReducer(), makeTestRuntime())
        val initialState = store.state.value

        // When
        store.send("search abc")

        // Then
        assertEquals(TestState(), initialState)
        assertEquals(listOf("search abc"), store.state.value.processed)
    }

    // spectra-scenario: shared-presentation-store / An intent sent while another is processed
    /** 驗證發佈狀態時送出的意圖排在目前的意圖之後處理，每個意圖各發佈一次狀態 */
    @Test
    fun send_發佈時觀察者再送意圖_目前的意圖完成後才處理() = runTest {
        // Given
        val store = Store(TestReducer(outputs = { listOf("$it done") }), makeTestRuntime())
        val published = mutableListOf<List<String>>()
        observe(store.state) { state ->
            published.add(state.processed)
            if (state.processed == listOf("first")) store.send("second")
        }

        // When
        store.send("first")

        // Then
        assertEquals(listOf(emptyList(), listOf("first"), listOf("first", "second")), published)
        assertEquals(listOf("first done", "second done"), store.takeOutputs())
    }

    /** 驗證一個意圖先發佈狀態，再送出輸出，最後才啟動副作用 */
    @Test
    fun send_一個意圖_依序發佈狀態與輸出再啟動副作用() = runTest {
        // Given
        val reducer = TestReducer(outputs = { if (it == "save") listOf("saving") else emptyList() }) { intent ->
            if (intent == "save") listOf(commitEffect { CommitResult.Completed("saved") }) else emptyList()
        }
        val store = Store(reducer, makeTestRuntime())
        val seen = mutableListOf<String>()
        observe(store.state.drop(1)) {
            seen.add("狀態：輸出 ${store.outputSequence.value}，寫入 ${store.runningCommitKeys}")
        }
        observe(store.outputSequence.drop(1)) {
            seen.add("輸出：狀態 ${store.state.value.processed}，寫入 ${store.runningCommitKeys}")
        }

        // When
        store.send("save")

        // Then
        assertEquals(listOf("狀態：輸出 0，寫入 []", "輸出：狀態 [save]，寫入 []"), seen)
        assertEquals(listOf<EffectKey>(TestKey.SAVE), store.runningCommitKeys)
    }

    // spectra-scenario: shared-presentation-store / A side effect without anything to wait for
    /** 驗證沒有要等待的副作用也在 `send` 返回後才開始，回報的意圖之後才處理 */
    @Test
    fun send_副作用立即回報_返回後才開始執行() = runTest {
        // Given
        var hasBegun = false
        val reducer = TestReducer { intent ->
            val load = runEffect(TestKey.LOAD) {
                hasBegun = true
                emit("loaded")
            }
            if (intent == "load") listOf(load) else emptyList()
        }
        val store = Store(reducer, makeTestRuntime())

        // When
        store.send("load")
        val hasBegunAfterSend = hasBegun
        val processedAfterSend = store.state.value.processed
        runCurrent()

        // Then
        assertFalse(hasBegunAfterSend)
        assertEquals(listOf("load"), processedAfterSend)
        assertEquals(listOf("load", "loaded"), store.state.value.processed)
        assertEquals(emptyList(), store.runningEffectKeys)
    }

    /** 驗證 `compute` 在計算用的派送器執行，其中回報的意圖仍在主派送器處理完才返回 */
    @Test
    fun compute_副作用與寫入中呼叫_在計算派送器執行而回報在主派送器() = runTest {
        // Given
        val running = ArrayDeque<String>()
        val visited = mutableListOf<String>()
        fun record(step: String) {
            visited.add("$step @ ${running.lastOrNull() ?: "test"}")
        }
        lateinit var store: Store<TestState, String, String>
        val reducer = TestReducer { intent ->
            record("reduce $intent")
            when (intent) {
                "load" -> listOf(
                    runEffect(TestKey.LOAD) {
                        compute {
                            record("compute")
                            emit("loaded")
                            record("after ${store.state.value.processed.last()}")
                        }
                    },
                )

                "save" -> listOf(
                    commitEffect {
                        compute { record("commit compute") }
                        CommitResult.Completed("saved")
                    },
                )

                else -> emptyList()
            }
        }
        val runtime = StoreRuntime(
            mainDispatcher = MarkingDispatcher("main", running, StandardTestDispatcher(testScheduler)),
            computeDispatcher = MarkingDispatcher("compute", running, StandardTestDispatcher(testScheduler)),
            isMainThread = { true },
            faultReporter = RecordingFaultReporter(),
        )
        store = Store(reducer, runtime)

        // When
        store.send("load")
        runCurrent()
        store.send("save")
        runCurrent()

        // Then
        val expected = listOf(
            "reduce load @ test",
            "compute @ compute",
            "reduce loaded @ main",
            "after loaded @ compute",
            "reduce save @ test",
            "commit compute @ compute",
            "reduce saved @ main",
        )
        assertEquals(expected, visited)
    }

    // spectra-scenario: shared-presentation-store / Restarting a keyed effect
    /** 驗證同鍵的新副作用不等舊的結束就啟動，舊的取消，只有新的回報 */
    @Test
    fun send_啟動同鍵並取消前一個_只有後者回報() = runTest {
        // Given
        val gates = mapOf("first" to CompletableDeferred<Unit>(), "second" to CompletableDeferred<Unit>())
        val started = mutableListOf<String>()
        val ended = mutableListOf<String>()
        val reducer = TestReducer { intent ->
            val gate = gates[intent]
            if (gate == null) {
                emptyList()
            } else {
                listOf(
                    runEffect(TestKey.LOAD, cancelInFlight = true) {
                        started.add(intent)
                        try {
                            gate.await()
                            emit("$intent loaded")
                        } finally {
                            ended.add(intent)
                        }
                    },
                )
            }
        }
        val store = Store(reducer, makeTestRuntime())
        store.send("first")
        runCurrent()

        // When
        store.send("second")
        runCurrent()
        val startedBeforeReads = started.toList()
        val endedBeforeReads = ended.toList()
        gates.values.forEach { it.complete(Unit) }
        runCurrent()

        // Then
        assertEquals(listOf("first", "second"), startedBeforeReads)
        assertEquals(listOf("first"), endedBeforeReads)
        assertEquals(listOf("first", "second", "second loaded"), store.state.value.processed)
    }

    // spectra-scenario: shared-presentation-store / A cancelled effect still receives a value
    /** 驗證被取消的副作用在不可取消的讀取返回後回報的意圖不會送到 reducer */
    @Test
    fun emit_副作用已經取消_reducer收不到意圖而且副作用停止() = runTest {
        // Given
        var pendingRead: Continuation<String>? = null
        val shieldedRead = CompletableDeferred<String>()
        val received = mutableListOf<String>()
        val continued = mutableListOf<String>()
        val reducer = TestReducer { intent ->
            when (intent) {
                "load" -> listOf(
                    runEffect(TestKey.LOAD) {
                        val value = suspendCoroutine<String> { pendingRead = it }
                        received.add(value)
                        emit(value)
                        continued.add(value)
                    },
                    runEffect(TestKey.LOAD) {
                        withContext(NonCancellable) {
                            val value = shieldedRead.await()
                            received.add(value)
                            emit(value)
                            continued.add(value)
                        }
                    },
                )

                "cancel" -> listOf(Effect.Cancel(TestKey.LOAD))

                else -> emptyList()
            }
        }
        val store = Store(reducer, makeTestRuntime())
        store.send("load")
        runCurrent()
        store.send("cancel")

        // When
        pendingRead?.resume("plain value")
        shieldedRead.complete("shielded value")
        runCurrent()

        // Then
        assertEquals(setOf("plain value", "shielded value"), received.toSet())
        assertEquals(emptyList(), continued)
        assertEquals(listOf("load", "cancel"), store.state.value.processed)
        assertFalse(store.hasUnfinishedEffects)
    }

    /** 驗證 `Cancel` 取消同鍵的全部副作用，其他鍵的不受影響 */
    @Test
    fun send_取消識別鍵_同鍵的副作用全部停止() = runTest {
        // Given
        val ended = mutableListOf<TestKey>()
        val reducer = TestReducer { intent ->
            when (intent) {
                "start" -> listOf(
                    waiting(TestKey.LOAD, ended),
                    waiting(TestKey.LOAD, ended),
                    waiting(TestKey.SAVE, ended),
                )

                "cancel" -> listOf(Effect.Cancel(TestKey.LOAD))

                else -> emptyList()
            }
        }
        val store = Store(reducer, makeTestRuntime())
        store.send("start")
        runCurrent()

        // When
        store.send("cancel")
        runCurrent()

        // Then
        assertEquals(listOf(TestKey.LOAD, TestKey.LOAD), ended)
        assertEquals(listOf<EffectKey>(TestKey.SAVE), store.runningEffectKeys)
    }

    // spectra-scenario: shared-presentation-store / A side effect fails unexpectedly
    /** 驗證副作用丟出例外時回報不含訊息的錯誤並處理失敗意圖，其他副作用繼續 */
    @Test
    fun send_副作用丟出例外_回報並處理失敗意圖() = runTest {
        // Given
        val reporter = RecordingFaultReporter()
        val reducer = TestReducer { intent ->
            if (intent == "load") {
                listOf(
                    waiting(TestKey.SAVE),
                    runEffect(TestKey.LOAD, failureIntent = "load failed") { error("Amy 1200") },
                )
            } else {
                emptyList()
            }
        }
        val store = Store(reducer, makeTestRuntime(reporter))

        // When
        store.send("load")
        runCurrent()

        // Then
        assertEquals(listOf("load", "load failed"), store.state.value.processed)
        assertEquals(
            listOf(Fault(StoreFaultKind.EFFECT_FAILED, "TestReducer：LOAD，IllegalStateException")),
            reporter.faults.toList(),
        )
        assertEquals(listOf<EffectKey>(TestKey.SAVE), store.runningEffectKeys)
    }

    /** 驗證沒有失敗意圖的副作用丟出例外時只回報，不送出任何意圖 */
    @Test
    fun send_沒有失敗意圖的副作用丟出例外_只回報() = runTest {
        // Given
        val reporter = RecordingFaultReporter()
        val reducer = TestReducer { listOf(runEffect(TestKey.LOAD) { error("note") }) }
        val store = Store(reducer, makeTestRuntime(reporter))

        // When
        store.send("load")
        runCurrent()

        // Then
        assertEquals(listOf("load"), store.state.value.processed)
        assertEquals(listOf(StoreFaultKind.EFFECT_FAILED), reporter.faults.map { it.kind })
    }

    // spectra-scenario: shared-presentation-store / A timeout inside a side effect
    /** 驗證沒有被取消的副作用內逾時算失敗，處理失敗意圖 */
    @Test
    fun send_副作用內逾時_視為失敗() = runTest {
        // Given
        val reporter = RecordingFaultReporter()
        val reducer = TestReducer { intent ->
            val load = runEffect(TestKey.LOAD, failureIntent = "load failed") {
                withTimeout(1_000) { CompletableDeferred<Unit>().await() }
            }
            if (intent == "load") listOf(load) else emptyList()
        }
        val store = Store(reducer, makeTestRuntime(reporter))

        // When
        store.send("load")
        advanceUntilIdle()

        // Then
        assertEquals(listOf("load", "load failed"), store.state.value.processed)
        assertEquals(
            listOf(Fault(StoreFaultKind.EFFECT_FAILED, "TestReducer：LOAD，TimeoutCancellationException")),
            reporter.faults.toList(),
        )
    }

    // spectra-scenario: shared-presentation-store / A reducer raises an exception
    /** 驗證 reducer 丟出例外時回報、狀態不變，下一個意圖照常處理 */
    @Test
    fun send_reducer丟出例外_回報後狀態不變並處理下一個() = runTest {
        // Given
        val reporter = RecordingFaultReporter()
        val reducer = TestReducer { intent ->
            check(intent != "bad") { "Amy 1200" }
            emptyList()
        }
        val store = Store(reducer, makeTestRuntime(reporter))

        // When
        store.send("bad")
        store.send("good")

        // Then
        assertEquals(listOf("good"), store.state.value.processed)
        assertEquals(
            listOf(Fault(StoreFaultKind.REDUCER_FAILED, "TestReducer：IllegalStateException")),
            reporter.faults.toList(),
        )
    }

    /** 驗證佇列中的意圖讓 reducer 丟出例外時，排在後面的仍會處理 */
    @Test
    fun send_佇列中的意圖讓reducer丟出例外_後面的照常處理() = runTest {
        // Given
        val reporter = RecordingFaultReporter()
        val reducer = TestReducer { intent ->
            check(intent != "bad")
            emptyList()
        }
        val store = Store(reducer, makeTestRuntime(reporter))
        observe(store.state) { state ->
            if (state.processed == listOf("first")) {
                store.send("bad")
                store.send("next")
            }
        }

        // When
        store.send("first")

        // Then
        assertEquals(listOf("first", "next"), store.state.value.processed)
        assertEquals(listOf(StoreFaultKind.REDUCER_FAILED), reporter.faults.map { it.kind })
    }

    /** 驗證 reducer 丟出 `Error` 類時不接住也不回報，之後仍可處理意圖 */
    @Test
    fun send_reducer丟出Error_不接住() = runTest {
        // Given
        val reporter = RecordingFaultReporter()
        val reducer = TestReducer { intent ->
            if (intent == "bad") throw AssertionError("boom") else emptyList()
        }
        val store = Store(reducer, makeTestRuntime(reporter))

        // When
        val error = assertFailsWith<AssertionError> { store.send("bad") }
        store.send("good")

        // Then
        assertEquals("boom", error.message)
        assertEquals(listOf("good"), store.state.value.processed)
        assertEquals(emptyList(), reporter.faults.toList())
    }

    /** 驗證副作用丟出 `Error` 類時不接住，讓測試失敗 */
    @Test
    fun send_副作用丟出Error_不接住() {
        // Given
        val reporter = RecordingFaultReporter()

        // When
        val error = assertFailsWith<AssertionError> {
            runTest {
                val reducer = TestReducer { listOf(runEffect(TestKey.LOAD) { throw AssertionError("boom") }) }
                Store(reducer, makeTestRuntime(reporter)).send("load")
                runCurrent()
            }
        }

        // Then
        assertEquals("boom", error.message)
        assertEquals(emptyList(), reporter.faults.toList())
    }

    /** 驗證寫入副作用丟出 `Error` 類時不當成寫入失敗，讓測試失敗 */
    @Test
    fun send_寫入丟出Error_不接住() {
        // Given
        val reporter = RecordingFaultReporter()

        // When
        val error = assertFailsWith<AssertionError> {
            runTest {
                val reducer = TestReducer { listOf(commitEffect { throw AssertionError("boom") }) }
                Store(reducer, makeTestRuntime(reporter)).send("save")
                runCurrent()
            }
        }

        // Then
        assertEquals("boom", error.message)
        assertEquals(emptyList(), reporter.faults.toList())
    }

    /** 驗證寫入回傳失敗時，開著的 Store 只處理它的意圖，不算錯誤 */
    @Test
    fun send_寫入回傳失敗_處理意圖而不回報() = runTest {
        // Given
        val reporter = RecordingFaultReporter()
        val reducer = TestReducer { intent ->
            val save = commitEffect { CommitResult.Failed("rejected", code = "constraint") }
            if (intent == "save") listOf(save) else emptyList()
        }
        val store = Store(reducer, makeTestRuntime(reporter))

        // When
        store.send("save")
        runCurrent()

        // Then
        assertEquals(listOf("save", "rejected"), store.state.value.processed)
        assertEquals(emptyList(), reporter.faults.toList())
        assertEquals(emptyList(), store.runningCommitKeys)
    }

    /** 驗證開著時寫入丟出一般例外或取消例外都算失敗：回報並處理失敗意圖 */
    @Test
    fun send_寫入丟出例外_回報並處理失敗意圖() = runTest {
        for (error in listOf(IllegalStateException("Amy 1200"), CancellationException("cancelled"))) {
            // Given
            val reporter = RecordingFaultReporter()
            val reducer = TestReducer { intent ->
                if (intent == "save") listOf(commitEffect { throw error }) else emptyList()
            }
            val store = Store(reducer, makeTestRuntime(reporter))

            // When
            store.send("save")
            runCurrent()

            // Then
            assertEquals(listOf("save", "SAVE failed"), store.state.value.processed)
            assertEquals(
                listOf(Fault(StoreFaultKind.EFFECT_FAILED, "TestReducer：SAVE，${error::class.simpleName}")),
                reporter.faults.toList(),
            )
        }
    }

    // spectra-scenario: shared-presentation-store / An effect with the same key is started
    /** 驗證同鍵的副作用啟動與取消都不影響進行中的寫入，寫入仍回報結果 */
    @Test
    fun send_啟動同鍵的副作用再取消_寫入仍然完成() = runTest {
        // Given
        val gate = CompletableDeferred<Unit>()
        val reducer = TestReducer { intent ->
            when (intent) {
                "save" -> listOf(
                    commitEffect {
                        gate.await()
                        CommitResult.Completed("saved")
                    },
                )

                "restart" -> listOf(
                    runEffect(TestKey.SAVE, cancelInFlight = true) { awaitCancellation() },
                    Effect.Cancel(TestKey.SAVE),
                )

                else -> emptyList()
            }
        }
        val store = Store(reducer, makeTestRuntime())
        store.send("save")
        runCurrent()

        // When
        store.send("restart")
        runCurrent()
        gate.complete(Unit)
        runCurrent()

        // Then
        assertEquals(listOf("save", "restart", "saved"), store.state.value.processed)
        assertEquals(emptyList(), store.runningCommitKeys)
    }

    // spectra-scenario: shared-presentation-store / Leaving immediately after saving
    /** 驗證送出後立刻關閉時寫入仍完成，關閉的 Store 不再處理它回報的意圖 */
    @Test
    fun close_送出儲存後立刻關閉_寫入仍然完成() = runTest {
        // Given
        var isStored = false
        val reporter = RecordingFaultReporter()
        val reducer = TestReducer { intent ->
            val save = commitEffect {
                isStored = true
                CommitResult.Completed("saved")
            }
            if (intent == "save") listOf(save) else emptyList()
        }
        val store = Store(reducer, makeTestRuntime(reporter))

        // When
        store.send("save")
        store.close()
        val isStoredBeforeReturning = isStored
        runCurrent()

        // Then
        assertFalse(isStoredBeforeReturning)
        assertTrue(isStored)
        assertEquals(listOf("save"), store.state.value.processed)
        assertEquals(emptyList(), reporter.faults.toList())
    }

    // spectra-scenario: shared-presentation-store / The write fails after the store was closed
    /** 驗證關閉後的失敗以一次回報交出失敗的種類，不含例外的訊息 */
    @Test
    fun close_寫入在關閉後失敗_交給回報入口() = runTest {
        for (code in listOf("constraint", "IllegalStateException")) {
            // Given
            val gate = CompletableDeferred<Unit>()
            val reporter = RecordingFaultReporter()
            val reducer = TestReducer {
                listOf(
                    commitEffect {
                        gate.await()
                        if (code == "constraint") CommitResult.Failed("SAVE failed", code) else error("Amy 1200")
                    },
                )
            }
            val store = Store(reducer, makeTestRuntime(reporter))
            store.send("save")
            runCurrent()
            store.close()

            // When
            gate.complete(Unit)
            runCurrent()

            // Then
            assertEquals(
                listOf(Fault(StoreFaultKind.LATE_COMMIT_FAILED, "TestReducer：SAVE，$code")),
                reporter.faults.toList(),
            )
            assertEquals(listOf("save"), store.state.value.processed)
        }
    }

    /** 驗證只有關閉後才失敗、而且使用者要求的寫入會讓次數增加，每次失敗增加一次 */
    @Test
    fun lateFailureCount_寫入失敗的各種時機_只計入關閉後需要告知的失敗() = runTest {
        for (case in lateFailureCases) {
            // Given
            val gate = CompletableDeferred<Unit>()
            val runtime = makeTestRuntime()
            val reducer = TestReducer { intent ->
                val save = commitEffect(case.notice) {
                    gate.await()
                    if (case.isFailing) CommitResult.Failed("failed", "constraint") else CommitResult.Completed("saved")
                }
                if (intent == "save") listOf(save) else emptyList()
            }
            val store = Store(reducer, runtime)
            repeat(case.writeCount) { store.send("save") }
            runCurrent()
            if (case.isClosed) store.close()

            // When
            gate.complete(Unit)
            runCurrent()

            // Then
            assertEquals(case.expectedCount, runtime.lateFailureCount.value, case.name)
        }
    }

    /** 驗證只有代表程式寫錯的種類標為程式錯誤，讀取失敗與關閉後的寫入失敗不是 */
    @Test
    fun isProgrammingError_各種回報_只有程式寫錯的為真() {
        // When
        val programmingErrors = StoreFaultKind.entries.filter { it.isProgrammingError }

        // Then
        assertEquals(
            listOf(StoreFaultKind.OFF_MAIN_THREAD, StoreFaultKind.REDUCER_FAILED, StoreFaultKind.EFFECT_FAILED),
            programmingErrors,
        )
    }

    /** 驗證鍵帶有參數時，回報只有鍵的型別名稱，不含參數 */
    @Test
    fun report_鍵帶有客戶名稱_只回報型別名稱() = runTest {
        // Given
        val reporter = RecordingFaultReporter()
        val reducer = TestReducer {
            listOf(Effect.Run(CustomerKey("Amy"), cancelInFlight = false, failureIntent = null) { error("Amy 1200") })
        }
        val store = Store(reducer, makeTestRuntime(reporter))

        // When
        store.send("load")
        runCurrent()

        // Then
        assertEquals(
            listOf(Fault(StoreFaultKind.EFFECT_FAILED, "TestReducer：CustomerKey，IllegalStateException")),
            reporter.faults.toList(),
        )
        store.close()
    }

    /** 驗證鍵帶有參數時，讀取失敗的記錄只有鍵的型別名稱與失敗的種類，不含參數 */
    @Test
    fun reportLoadFailure_鍵帶有客戶名稱_只回報型別名稱() = runTest {
        // Given
        val reporter = RecordingFaultReporter()
        val reducer = TestReducer {
            listOf(
                Effect.Run(CustomerKey("Amy"), cancelInFlight = false, failureIntent = null) {
                    reportLoadFailure("UNREADABLE")
                },
            )
        }
        val store = Store(reducer, makeTestRuntime(reporter))

        // When
        store.send("load")
        runCurrent()

        // Then
        assertEquals(
            listOf(Fault(StoreFaultKind.LOAD_FAILED, "TestReducer：CustomerKey，UNREADABLE")),
            reporter.faults.toList(),
        )
        store.close()
    }

    // spectra-scenario: shared-presentation-store / Waiting for pending writes
    /** 驗證 `waitForCommits` 等到寫入的結果接著啟動的寫入也結束 */
    @Test
    fun waitForCommits_寫入結果啟動第二個寫入_等到第二個結束() = runTest {
        // Given
        val first = CompletableDeferred<Unit>()
        val second = CompletableDeferred<Unit>()
        val reducer = TestReducer { intent ->
            when (intent) {
                "save" -> listOf(
                    commitEffect {
                        first.await()
                        CommitResult.Completed("save again")
                    },
                )

                "save again" -> listOf(
                    commitEffect {
                        second.await()
                        CommitResult.Completed("saved")
                    },
                )

                else -> emptyList()
            }
        }
        val runtime = makeTestRuntime()
        val store = Store(reducer, runtime)
        store.send("save")
        var hasReturned = false
        launch {
            runtime.waitForCommits()
            hasReturned = true
        }
        runCurrent()

        // When
        first.complete(Unit)
        runCurrent()
        val hasReturnedAfterFirst = hasReturned
        second.complete(Unit)
        runCurrent()

        // Then
        assertFalse(hasReturnedAfterFirst)
        assertTrue(hasReturned)
        assertEquals(listOf("save", "save again", "saved"), store.state.value.processed)
    }

    // spectra-scenario: shared-presentation-store / Closing a store with a running effect
    // spectra-scenario: swift-export-interop / An element with a shared store is removed
    /** 驗證關閉時取消讀取中的副作用，之後沒有新的狀態與輸出，串流也不結束 */
    @Test
    fun close_副作用讀取中_取消而且沒有新的值() = runTest {
        // Given
        val source = MutableSharedFlow<String>(extraBufferCapacity = 1)
        var hasEnded = false
        val reducer = TestReducer(outputs = { if (it == "rows") listOf("shown") else emptyList() }) { intent ->
            val load = runEffect(TestKey.LOAD) {
                try {
                    source.collect { emit(it) }
                } finally {
                    hasEnded = true
                }
            }
            if (intent == "load") listOf(load) else emptyList()
        }
        val store = Store(reducer, makeTestRuntime())
        store.send("load")
        runCurrent()
        val states = mutableListOf<List<String>>()
        val signals = mutableListOf<Long>()
        val stateObserver = observe(store.state) { states.add(it.processed) }
        val signalObserver = observe(store.outputSequence) { signals.add(it) }

        // When
        store.close()
        store.close()
        source.tryEmit("rows")
        runCurrent()

        // Then
        assertTrue(hasEnded)
        assertEquals(listOf(listOf("load")), states)
        assertEquals(listOf(0L), signals)
        assertTrue(stateObserver.isActive)
        assertTrue(signalObserver.isActive)
        assertEquals(emptyList(), store.runningEffectKeys)
        assertFalse(store.hasUnfinishedEffects)
    }

    // spectra-scenario: shared-presentation-store / Sending after closing
    /** 驗證關閉後送出的意圖不執行 reducer、不回報錯誤，狀態停在最後的值 */
    @Test
    fun send_已經關閉_reducer不執行() = runTest {
        // Given
        var reduceCount = 0
        val reporter = RecordingFaultReporter()
        val reducer = TestReducer {
            reduceCount++
            emptyList()
        }
        val store = Store(reducer, makeTestRuntime(reporter))
        store.send("before")
        store.close()

        // When
        store.send("after")
        runCurrent()

        // Then
        assertEquals(1, reduceCount)
        assertEquals(listOf("before"), store.state.value.processed)
        assertEquals(emptyList(), store.takeOutputs())
        assertEquals(emptyList(), reporter.faults.toList())
    }

    // spectra-scenario: shared-presentation-store / Closing while an intent is processed
    /** 驗證處理途中關閉時輸出丟棄、讀取不啟動、寫入照常完成 */
    @Test
    fun close_發佈狀態時關閉_只有寫入照常啟動() = runTest {
        // Given
        var hasLoaded = false
        var hasWritten = false
        val reducer = TestReducer(outputs = { listOf("saved") }) {
            listOf(
                runEffect(TestKey.LOAD) { hasLoaded = true },
                commitEffect {
                    hasWritten = true
                    CommitResult.Completed("saved")
                },
            )
        }
        val store = Store(reducer, makeTestRuntime())
        observe(store.state) { if (it.processed == listOf("start")) store.close() }

        // When
        store.send("start")
        runCurrent()

        // Then
        assertEquals(emptyList(), store.takeOutputs())
        assertEquals(0L, store.outputSequence.value)
        assertFalse(hasLoaded)
        assertTrue(hasWritten)
        assertEquals(listOf("start"), store.state.value.processed)
    }

    // spectra-scenario: shared-presentation-store / A save is queued when the store is closed
    /** 驗證關閉前已經排入佇列的儲存仍在返回前處理並寫入，之後送出的意圖沒有作用 */
    @Test
    fun close_儲存的意圖還在佇列_仍然處理並寫入() = runTest {
        // Given
        var hasLoaded = false
        var hasWritten = false
        val reducer = TestReducer(outputs = { if (it == "save") listOf("closing") else emptyList() }) { intent ->
            val save = commitEffect {
                hasWritten = true
                CommitResult.Completed("saved")
            }
            if (intent == "save") listOf(runEffect(TestKey.LOAD) { hasLoaded = true }, save) else emptyList()
        }
        val store = Store(reducer, makeTestRuntime())
        observe(store.state) { state ->
            if (state.processed == listOf("change")) {
                store.send("save")
                store.close()
            }
        }

        // When
        store.send("change")
        val processedAfterSend = store.state.value.processed
        store.send("after")
        runCurrent()

        // Then
        assertEquals(listOf("change", "save"), processedAfterSend)
        assertEquals(listOf("change", "save"), store.state.value.processed)
        assertEquals(emptyList(), store.takeOutputs())
        assertFalse(hasLoaded)
        assertTrue(hasWritten)
    }

    // spectra-scenario: shared-presentation-store / Sending from another thread
    /** 驗證其他執行緒送出的意圖回報一次錯誤，並改在主執行緒處理 */
    @Test
    fun send_不在主執行緒_回報後改在主執行緒處理() = runTest {
        // Given
        val reporter = RecordingFaultReporter()
        var isOnMain = true
        val store = Store(TestReducer(), makeTestRuntime(reporter, isMainThread = { isOnMain }))

        // When
        isOnMain = false
        store.send("typed")
        val processedBeforeMain = store.state.value.processed
        isOnMain = true
        runCurrent()

        // Then
        assertEquals(emptyList(), processedBeforeMain)
        assertEquals(listOf("typed"), store.state.value.processed)
        assertEquals(listOf(Fault(StoreFaultKind.OFF_MAIN_THREAD, "TestReducer：send")), reporter.faults.toList())
    }

    // spectra-scenario: shared-presentation-store / Taking outputs from another thread
    /** 驗證其他執行緒取輸出時拿到空清單並回報，輸出留給主執行緒 */
    @Test
    fun takeOutputs_不在主執行緒_回傳空清單並保留輸出() = runTest {
        // Given
        val reporter = RecordingFaultReporter()
        var isOnMain = true
        val reducer = TestReducer(outputs = { listOf("saved") })
        val store = Store(reducer, makeTestRuntime(reporter, isMainThread = { isOnMain }))
        store.send("save")

        // When
        isOnMain = false
        val takenElsewhere = store.takeOutputs()
        isOnMain = true
        val takenOnMain = store.takeOutputs()

        // Then
        assertEquals(emptyList(), takenElsewhere)
        assertEquals(listOf("saved"), takenOnMain)
        assertEquals(
            listOf(Fault(StoreFaultKind.OFF_MAIN_THREAD, "TestReducer：takeOutputs")),
            reporter.faults.toList(),
        )
    }

    /** 驗證其他執行緒呼叫 `close` 時回報，並改在主執行緒關閉 */
    @Test
    fun close_不在主執行緒_回報後改在主執行緒關閉() = runTest {
        // Given
        val reporter = RecordingFaultReporter()
        var isOnMain = true
        val store = Store(TestReducer(), makeTestRuntime(reporter, isMainThread = { isOnMain }))

        // When
        isOnMain = false
        store.close()
        isOnMain = true
        store.send("before")
        runCurrent()
        store.send("after")

        // Then
        assertEquals(listOf("before"), store.state.value.processed)
        assertEquals(listOf(Fault(StoreFaultKind.OFF_MAIN_THREAD, "TestReducer：close")), reporter.faults.toList())
    }

    /** 驗證多個意圖的輸出依送出順序保留到取走，每個只取到一次 */
    @Test
    fun takeOutputs_多個意圖的輸出_依序且只取到一次() = runTest {
        // Given
        val store = Store(TestReducer(outputs = { listOf("$it output") }), makeTestRuntime())
        store.send("a")
        store.send("b")

        // When
        val first = store.takeOutputs()
        val second = store.takeOutputs()

        // Then
        assertEquals(listOf("a output", "b output"), first)
        assertEquals(emptyList(), second)
    }

    // spectra-scenario: shared-presentation-store / Two outputs of one intent
    /** 驗證一個意圖的兩個輸出只通知一次，依序各取到一次 */
    @Test
    fun send_一個意圖兩個輸出_只通知一次() = runTest {
        // Given
        val store = Store(TestReducer(outputs = { listOf("saved", "close") }), makeTestRuntime())
        val signals = mutableListOf<Long>()
        observe(store.outputSequence) { signals.add(it) }

        // When
        store.send("save")

        // Then
        assertEquals(listOf(0L, 2L), signals)
        assertEquals(listOf("saved", "close"), store.takeOutputs())
        assertEquals(emptyList(), store.takeOutputs())
    }

    // spectra-scenario: shared-presentation-store / An output emitted while the screen is covered
    /** 驗證停止觀察期間送出的輸出，在重新觀察時收到通知並只取到一次 */
    @Test
    fun outputSequence_停止觀察期間送出_重新觀察時收到通知() = runTest {
        // Given
        val store = Store(TestReducer(outputs = { listOf("saved") }), makeTestRuntime())
        observe(store.outputSequence) {}.cancel()

        // When
        store.send("save")
        val signals = mutableListOf<Long>()
        observe(store.outputSequence) { signals.add(it) }

        // Then
        assertEquals(listOf(1L), signals)
        assertEquals(listOf("saved"), store.takeOutputs())
        assertEquals(emptyList(), store.takeOutputs())
    }

    /** 驗證關閉時還沒取走的輸出丟棄 */
    @Test
    fun close_還有沒取走的輸出_丟棄() = runTest {
        // Given
        val store = Store(TestReducer(outputs = { listOf("saved") }), makeTestRuntime())
        store.send("save")

        // When
        store.close()

        // Then
        assertEquals(emptyList(), store.takeOutputs())
    }

    /** 驗證主派送器不需要排隊時建立 [StoreRuntime] 失敗 */
    @Test
    fun create_主派送器直接執行_丟出例外() {
        // Given
        val dispatcher = Dispatchers.Unconfined

        // When
        val failure = assertFailsWith<IllegalArgumentException> {
            StoreRuntime(dispatcher, Dispatchers.Default, { true }, RecordingFaultReporter())
        }

        // Then
        assertTrue(failure.message.orEmpty().contains("直接執行"))
    }

    /**
     * 在發佈的當下同步觀察串流
     *
     * @param T 串流元素的型別
     * @param flow 要觀察的串流
     * @param onValue 收到值時執行
     * @return 觀察中的工作，測試結束時取消
     */
    private fun <T> TestScope.observe(flow: Flow<T>, onValue: (T) -> Unit): Job =
        backgroundScope.launch(UnconfinedTestDispatcher(testScheduler)) { flow.collect { onValue(it) } }

    /**
     * 建立取消前不會結束的副作用
     *
     * @param key 副作用的鍵
     * @param ended 副作用結束時記下自己的鍵
     * @return 一直等到被取消的副作用
     */
    private fun waiting(key: TestKey, ended: MutableList<TestKey> = mutableListOf()): Effect.Run<String> =
        runEffect(key) {
            try {
                awaitCancellation()
            } finally {
                ended.add(key)
            }
        }

    /**
     * 帶有參數的副作用鍵
     *
     * @property customerName 客戶名稱，不可寫進 log
     */
    private data class CustomerKey(val customerName: String) : EffectKey

    /**
     * 執行工作期間記下派送器的名稱
     *
     * @property mark 派送器的名稱
     * @property running 正在執行的派送器名稱
     * @property delegate 實際排程的派送器
     */
    private class MarkingDispatcher(
        private val mark: String,
        private val running: ArrayDeque<String>,
        private val delegate: CoroutineDispatcher,
    ) : CoroutineDispatcher() {

        /**
         * 交給 [delegate] 排程，執行時記下名稱
         *
         * @param context 工作的 context
         * @param block 要執行的工作
         */
        override fun dispatch(context: CoroutineContext, block: Runnable) {
            delegate.dispatch(
                context,
                Runnable {
                    running.add(mark)
                    try {
                        block.run()
                    } finally {
                        running.removeLast()
                    }
                },
            )
        }
    }
}

/**
 * 寫入失敗的時機與應該增加的次數
 *
 * @property name 情境名稱，斷言失敗時顯示
 * @property notice 要不要告知使用者
 * @property isClosed 寫入結束前是否已經關閉
 * @property isFailing 寫入是否失敗
 * @property writeCount 寫入的次數
 * @property expectedCount 應該增加的次數
 */
private data class LateFailureCase(
    val name: String,
    val notice: LateFailureNotice,
    val isClosed: Boolean,
    val isFailing: Boolean,
    val writeCount: Int,
    val expectedCount: Long,
)

/** 寫入失敗的各種時機 */
private val lateFailureCases = listOf(
    LateFailureCase(
        name = "關閉後失敗兩次",
        notice = LateFailureNotice.TELL_USER,
        isClosed = true,
        isFailing = true,
        writeCount = 2,
        expectedCount = 2,
    ),
    LateFailureCase(
        name = "關閉後失敗，但使用者沒有要求這次寫入",
        notice = LateFailureNotice.LOG_ONLY,
        isClosed = true,
        isFailing = true,
        writeCount = 1,
        expectedCount = 0,
    ),
    LateFailureCase(
        name = "畫面還開著，原因由畫面顯示",
        notice = LateFailureNotice.TELL_USER,
        isClosed = false,
        isFailing = true,
        writeCount = 1,
        expectedCount = 0,
    ),
    LateFailureCase(
        name = "關閉後寫入成功",
        notice = LateFailureNotice.TELL_USER,
        isClosed = true,
        isFailing = false,
        writeCount = 1,
        expectedCount = 0,
    ),
)
