@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest

/** 測試 App 層級 Store 告知畫面關閉後才失敗的寫入 */
class AppSessionLateFailureTest {

    /** 受測 Store 的依賴 */
    private val fixture = AppSessionFixture()

    /** 資料可用的啟動結果 */
    private val available = LaunchReadiness.DataAvailable(LegacyDataState.IMPORTED)

    /** 驗證訂閱到的失敗次數記在狀態裡 */
    @Test
    fun send_失敗次數改變_記在狀態裡() = fixture.test {
        // Given
        send(Started)

        // When
        fixture.lateFailureCounts.value = 1

        // Then
        receive(LateFailureCountChanged(1)) { copy(lateFailureCount = 1) }
    }

    /** 驗證看過通知後不再顯示，之後的新失敗再告知一次 */
    @Test
    fun send_看過通知_只有新的失敗再告知() = withStore { runtime, store ->
        // Given
        recordFailures(runtime, times = 2)
        val noticed = store.state.value

        // When
        store.send(AppSessionIntent.LateFailureNoticeDismissed(shownCount = noticed.lateFailureCount))
        val dismissed = store.state.value
        recordFailures(runtime, times = 1)
        val failedAgain = store.state.value

        // Then
        assertEquals(2L, noticed.lateFailureCount)
        assertTrue(noticed.showsLateFailureNotice)
        assertFalse(dismissed.showsLateFailureNotice)
        assertTrue(failedAgain.showsLateFailureNotice)
    }

    /** 驗證通知顯示之後又有失敗時，按下看過仍會再告知一次 */
    @Test
    fun send_顯示之後又有失敗_按下看過仍要再告知() = withStore { runtime, store ->
        // Given
        recordFailures(runtime, times = 1)
        val shownCount = store.state.value.lateFailureCount
        recordFailures(runtime, times = 1)

        // When
        store.send(AppSessionIntent.LateFailureNoticeDismissed(shownCount))

        // Then
        assertTrue(store.state.value.showsLateFailureNotice)
    }

    /** 驗證回報的看過數量超過總數時以總數為準 */
    @Test
    fun send_看過的數量超過總數_之後的失敗仍告知() = withStore { runtime, store ->
        // Given
        recordFailures(runtime, times = 1)

        // When
        store.send(AppSessionIntent.LateFailureNoticeDismissed(shownCount = 5))
        recordFailures(runtime, times = 1)

        // Then
        assertTrue(store.state.value.showsLateFailureNotice)
    }

    /** 驗證建立 Store 之前發生的失敗也會告知 */
    @Test
    fun makeAppSessionStore_建立前已經有失敗_仍然告知() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式接上執行環境的次數
        // Given
        fixture.preparer.current = available
        val runtime = makeTestRuntime()
        runtime.addLateFailure()

        // When
        val store = fixture.openStore(this, runtime)
        val state = store.state.value
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1L, state.lateFailureCount)
        assertTrue(state.showsLateFailureNotice)
    }

    /** 驗證主內容看不到時先不告知，可以看到之後才告知 */
    @Test
    fun showsLateFailureNotice_鎖定中_解鎖後才告知() = withStore(isProtected = true) { runtime, store ->
        // Given
        recordFailures(runtime, times = 1)
        val whileLocked = store.state.value.showsLateFailureNotice

        // When
        store.send(AppSessionIntent.ScenePhaseChanged(SessionScenePhase.ACTIVE))
        testScheduler.runCurrent()

        // Then
        assertFalse(whileLocked)
        assertTrue(store.state.value.showsLateFailureNotice)
    }

    /**
     * 以資料可用的 Store 執行測試，結束時關閉
     *
     * @param isProtected 是否啟用 App 鎖定
     * @param body 使用執行環境與 Store 的測試內容
     * @return 測試的結果
     */
    private fun withStore(
        isProtected: Boolean = false,
        body: TestScope.(StoreRuntime, Store<AppSessionState, AppSessionIntent, AppSessionOutput>) -> Unit,
    ) = runTest {
        // 不用 `StoreTester`：受測的是由狀態算出的值
        fixture.saveProtection(isProtected)
        fixture.preparer.current = available
        val runtime = makeTestRuntime()
        val store = fixture.openStore(this, runtime)
        testScheduler.runCurrent()
        body(runtime, store)
        store.close()
        testScheduler.runCurrent()
    }

    /**
     * 記下幾次關閉後的失敗，並讓 Store 收到
     *
     * @param runtime Store 的執行環境
     * @param times 失敗次數
     */
    private fun TestScope.recordFailures(runtime: StoreRuntime, times: Int) {
        repeat(times) { runtime.addLateFailure() }
        testScheduler.runCurrent()
    }
}
