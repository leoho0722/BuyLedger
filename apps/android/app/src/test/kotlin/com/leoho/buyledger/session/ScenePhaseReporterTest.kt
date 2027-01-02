package com.leoho.buyledger.session

import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry
import com.leoho.buyledger.shared.presentation.session.SessionScenePhase
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試行程的生命週期轉成共用的場景階段 */
class ScenePhaseReporterTest {

    /** 收到的階段 */
    private val phases = mutableListOf<SessionScenePhase>()

    /** 驗證還沒有畫面時登記，立刻回報一次背景 */
    @Test
    fun addObserver_還沒有畫面_回報一次背景() {
        // Given
        val process = TestProcess(Lifecycle.State.CREATED)

        // When
        process.lifecycle.addObserver(ScenePhaseReporter(phases::add))

        // Then
        assertEquals(listOf(SessionScenePhase.BACKGROUND), phases)
    }

    /** 驗證在前景時登記，最後回報的是目前的階段 */
    @Test
    fun addObserver_已經在前景_回報目前的階段() {
        // Given
        val process = TestProcess(Lifecycle.State.RESUMED)

        // When
        process.lifecycle.addObserver(ScenePhaseReporter(phases::add))

        // Then
        assertEquals(listOf(SessionScenePhase.ACTIVE), phases)
    }

    /** 驗證進入前景與回到背景時依序回報，沒有重複 */
    @Test
    fun onStateChanged_進入前景再回到背景_依序回報() {
        // Given
        val process = TestProcess(Lifecycle.State.CREATED)
        process.lifecycle.addObserver(ScenePhaseReporter(phases::add))

        // When
        listOf(
            Lifecycle.Event.ON_START,
            Lifecycle.Event.ON_RESUME,
            Lifecycle.Event.ON_PAUSE,
            Lifecycle.Event.ON_STOP,
        ).forEach(process.lifecycle::handleLifecycleEvent)

        // Then
        val expected = listOf(
            SessionScenePhase.BACKGROUND,
            SessionScenePhase.INACTIVE,
            SessionScenePhase.ACTIVE,
            SessionScenePhase.INACTIVE,
            SessionScenePhase.BACKGROUND,
        )
        assertEquals(expected, phases)
    }

    /**
     * 代替整個行程的生命週期
     *
     * @param state 一開始的狀態
     */
    private class TestProcess(state: Lifecycle.State) : LifecycleOwner {

        /** 不檢查執行緒，單元測試沒有主執行緒 */
        override val lifecycle: LifecycleRegistry =
            LifecycleRegistry.createUnsafe(this).apply { currentState = state }
    }
}
