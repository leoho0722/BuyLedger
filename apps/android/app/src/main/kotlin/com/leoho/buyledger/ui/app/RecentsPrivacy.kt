package com.leoho.buyledger.ui.app

import android.app.Activity
import android.os.Build
import android.view.WindowManager
import androidx.activity.compose.LocalActivity
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect

/**
 * 啟用 App 鎖定時，最近使用的 App 不顯示畫面內容
 *
 * Android 12 只能連同截圖一起禁止，之後的版本仍可以截圖
 *
 * @param isProtected 是否隱藏內容
 */
@Composable
fun RecentsPrivacy(isProtected: Boolean) {
    val activity = LocalActivity.current ?: return
    SideEffect { activity.hideFromRecents(isProtected) }
}

/**
 * 設定系統可不可以把這個 Activity 的畫面用在最近使用的 App
 *
 * @receiver 顯示 App 內容的 Activity
 * @param isHidden 是否隱藏
 */
private fun Activity.hideFromRecents(isHidden: Boolean) {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        setRecentsScreenshotEnabled(!isHidden)
    } else if (isHidden) {
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
    } else {
        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }
}
