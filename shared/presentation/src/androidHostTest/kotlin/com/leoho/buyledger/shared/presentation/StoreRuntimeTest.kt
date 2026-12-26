package com.leoho.buyledger.shared.presentation

import java.util.concurrent.Executors
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.async
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext

/** 測試 [StoreRuntime] 在 Android 的組建中以真的執行緒執行寫入 */
class StoreRuntimeTest {

    /** 驗證寫入在主執行緒執行、計算在其他執行緒，`waitForCommits` 等到寫入結束 */
    @Test
    fun waitForCommits_Android上執行寫入_等到寫入結束() = runTest {
        // Given
        // JVM 的單元測試沒有 `Dispatchers.Main`，以單一執行緒代替
        val mainDispatcher = Executors.newSingleThreadExecutor().asCoroutineDispatcher()
        try {
            val mainThread = withContext(mainDispatcher) { Thread.currentThread() }
            val reporter = RecordingFaultReporter()
            val runtime = StoreRuntime(
                mainDispatcher = mainDispatcher,
                computeDispatcher = Dispatchers.Default,
                isMainThread = { Thread.currentThread() === mainThread },
                faultReporter = reporter,
            )
            val gate = CompletableDeferred<Unit>()
            var computedOnMainThread: Boolean? = null
            val reducer = TestReducer { intent ->
                val save = commitEffect {
                    gate.await()
                    compute { computedOnMainThread = Thread.currentThread() === mainThread }
                    CommitResult.Completed("saved")
                }
                if (intent == "save") listOf(save) else emptyList()
            }
            val store = withContext(mainDispatcher) { Store(reducer, runtime).also { it.send("save") } }
            val waiting = async(start = CoroutineStart.UNDISPATCHED) { runtime.waitForCommits() }
            val isWaiting = !waiting.isCompleted

            // When
            gate.complete(Unit)
            waiting.await()

            // Then
            assertTrue(isWaiting)
            assertEquals(false, computedOnMainThread)
            assertEquals(listOf("save", "saved"), withContext(mainDispatcher) { store.state.value.processed })
            assertEquals(emptyList(), reporter.faults.toList())
        } finally {
            mainDispatcher.close()
        }
    }
}
