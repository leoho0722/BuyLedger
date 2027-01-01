package com.leoho.buyledger.ui.fx

import androidx.compose.runtime.Composable
import com.android.tools.screenshot.PreviewTest
import com.leoho.buyledger.testing.ScreenScreenshots

/** 有匯率 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun FXScreenScreenshot() {
    FXScreenPreview()
}

/** 讀取中 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun FXScreenLoadingScreenshot() {
    FXScreenLoadingPreview()
}

/** 讀不到匯率 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun FXScreenFailedScreenshot() {
    FXScreenFailedPreview()
}
