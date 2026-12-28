package com.leoho.buyledger.ui.navigation

import androidx.activity.compose.LocalActivity
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewmodel.compose.viewModel

/**
 * 畫面每次出現時呼叫一次，包含切回分頁、從上層的畫面返回與解鎖
 *
 * 旋轉與切換語言會重建 Activity，但畫面沒有離開過，所以不呼叫；一個畫面只能使用一次
 *
 * 例外是在背景中因為設定改變 (旋轉、深色模式、語言或字體大小) 而重建 Activity，期間又上鎖：
 * 解鎖後看起來和單純重建相同，所以不會再呼叫一次，離開畫面再回來才會呼叫
 *
 * @param send 把畫面出現的意圖送給 Store
 */
@Composable
fun OnScreenAppeared(send: () -> Unit) {
    val appearance = viewModel { ScreenAppearance() }
    val activity = LocalActivity.current
    val currentSend by rememberUpdatedState(send)
    DisposableEffect(appearance) {
        if (appearance.isRecreating) appearance.isRecreating = false else currentSend()
        onDispose { appearance.isRecreating = activity?.isChangingConfigurations == true }
    }
}

/** 記住畫面離開的原因，壽命和返回堆疊的一層相同 */
private class ScreenAppearance : ViewModel() {

    /** 上一次離開是不是因為 Activity 要重建 */
    var isRecreating = false
}
