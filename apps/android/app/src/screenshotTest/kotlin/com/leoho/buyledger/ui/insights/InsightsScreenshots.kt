package com.leoho.buyledger.ui.insights

import androidx.compose.runtime.Composable
import com.android.tools.screenshot.PreviewTest
import com.leoho.buyledger.testing.ScreenScreenshots
import com.leoho.buyledger.testing.TallScreenshots

/** 有資料 */
@PreviewTest
@TallScreenshots
@Composable
private fun InsightsScreenScreenshot() {
    InsightsScreenPreview()
}

/** 資料不夠 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun InsightsScreenEmptyScreenshot() {
    InsightsScreenEmptyPreview()
}

/** 讀取中 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun InsightsScreenLoadingScreenshot() {
    InsightsScreenLoadingPreview()
}

/** 讀取失敗 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun InsightsScreenFailedScreenshot() {
    InsightsScreenFailedPreview()
}
