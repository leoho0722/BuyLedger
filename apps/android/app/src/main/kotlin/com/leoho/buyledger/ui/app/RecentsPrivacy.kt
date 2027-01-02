package com.leoho.buyledger.ui.app

import androidx.activity.compose.LocalActivity
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect

/**
 * 啟用 App 鎖定時，最近使用的 App 不顯示畫面內容；仍可以截圖
 *
 * @param isProtected 是否隱藏內容
 */
@Composable
fun RecentsPrivacy(isProtected: Boolean) {
    val activity = LocalActivity.current ?: return
    SideEffect { activity.setRecentsScreenshotEnabled(!isProtected) }
}
