package com.leoho.buyledger.session

import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.LifecycleOwner
import com.leoho.buyledger.shared.presentation.session.SessionScenePhase

/**
 * 把整個行程的生命週期轉成共用的場景階段；登記時回報一次目前的階段，之後只在改變時回報
 *
 * 搭配 `ProcessLifecycleOwner` 使用：它會延後判斷，旋轉造成的 Activity 重建不算進入背景
 *
 * @property report 接收階段的函式，在主執行緒呼叫
 */
class ScenePhaseReporter(private val report: (SessionScenePhase) -> Unit) : LifecycleEventObserver {

    /** 最近一次回報的階段 */
    private var reportedPhase: SessionScenePhase? = null

    /**
     * 生命週期改變
     *
     * @param source 行程的生命週期
     * @param event 不使用：登記時會逐一補送過去的事件，要看目前的狀態
     */
    override fun onStateChanged(source: LifecycleOwner, event: Lifecycle.Event) {
        val phase = when (source.lifecycle.currentState) {
            Lifecycle.State.RESUMED -> SessionScenePhase.ACTIVE

            Lifecycle.State.STARTED -> SessionScenePhase.INACTIVE

            Lifecycle.State.CREATED, Lifecycle.State.INITIALIZED, Lifecycle.State.DESTROYED ->
                SessionScenePhase.BACKGROUND
        }
        if (phase == reportedPhase) return
        reportedPhase = phase
        report(phase)
    }
}
