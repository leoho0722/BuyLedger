package com.leoho.buyledger.ui.app

import androidx.compose.runtime.Composable
import com.android.tools.screenshot.PreviewTest
import com.leoho.buyledger.testing.ScreenScreenshots

/** 等待解鎖 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun AppLockScreenScreenshot() {
    AppLockScreenPreview()
}

/** 解鎖失敗 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun AppLockScreenFailedScreenshot() {
    AppLockScreenFailedPreview()
}

/** 裝置沒有設定螢幕鎖定 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun AppLockScreenMissingScreenLockScreenshot() {
    AppLockScreenMissingScreenLockPreview()
}

/** 分頁列 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun AppTabBarScreenshot() {
    AppTabBarPreview()
}
