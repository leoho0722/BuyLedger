package com.leoho.buyledger.ui.aisummary

import androidx.compose.runtime.Composable
import com.android.tools.screenshot.PreviewTest
import com.leoho.buyledger.testing.ScreenScreenshots

/** 分析中 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun AISummarySheetAnalyzingScreenshot() {
    AISummarySheetAnalyzingPreview()
}

/** 逐字出現 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun AISummarySheetStreamingScreenshot() {
    AISummarySheetStreamingPreview()
}

/** 完成 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun AISummarySheetFinishedScreenshot() {
    AISummarySheetFinishedPreview()
}

/** 失敗 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun AISummarySheetFailedScreenshot() {
    AISummarySheetFailedPreview()
}

/** 自己的金鑰被拒絕 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun AISummarySheetOwnKeyRejectedScreenshot() {
    AISummarySheetOwnKeyRejectedPreview()
}
