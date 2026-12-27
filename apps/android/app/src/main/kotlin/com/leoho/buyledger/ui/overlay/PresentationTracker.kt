package com.leoho.buyledger.ui.overlay

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.ProvidableCompositionLocal
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf

/**
 * 記錄有沒有對話框、sheet 或選單正在顯示，而它們不在返回堆疊上
 *
 * 寫入失敗的通知要等它們關閉，否則兩個視窗會疊在一起
 */
@Stable
class PresentationTracker {

    /** 正在顯示的數量 */
    private var count by mutableIntStateOf(0)

    /** 目前有沒有任何一個正在顯示 */
    val isPresenting: Boolean
        get() = count > 0

    /** 登記一個開始顯示的視窗 */
    internal fun begin() {
        count += 1
    }

    /** 解除一個已經登記的視窗 */
    internal fun end() {
        count -= 1
    }
}

/** 目前使用的 [PresentationTracker]；App 以 `AppCoordinator.presentations` 取代，預覽與單獨測試的元件用預設值 */
val LocalPresentationTracker: ProvidableCompositionLocal<PresentationTracker> =
    staticCompositionLocalOf { PresentationTracker() }

/**
 * 顯示期間登記到 [LocalPresentationTracker]，關閉或離開畫面時解除
 *
 * @param isPresented 對話框、sheet 或選單是否正在顯示
 */
@Composable
fun TrackPresentation(isPresented: Boolean) {
    val tracker = LocalPresentationTracker.current
    DisposableEffect(tracker, isPresented) {
        if (isPresented) tracker.begin()
        onDispose { if (isPresented) tracker.end() }
    }
}
