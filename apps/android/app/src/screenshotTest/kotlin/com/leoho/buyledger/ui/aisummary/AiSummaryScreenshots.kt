package com.leoho.buyledger.ui.aisummary

import androidx.compose.runtime.Composable
import com.android.tools.screenshot.PreviewTest
import com.leoho.buyledger.testing.ScreenScreenshots

/** 分析中 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun AiSummarySheetAnalyzingScreenshot() {
    AiSummarySheetAnalyzingPreview()
}

/** 逐字出現 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun AiSummarySheetStreamingScreenshot() {
    AiSummarySheetStreamingPreview()
}

/** 完成 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun AiSummarySheetFinishedScreenshot() {
    AiSummarySheetFinishedPreview()
}

/** 失敗 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun AiSummarySheetFailedScreenshot() {
    AiSummarySheetFailedPreview()
}

/** 自己的金鑰被拒絕 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun AiSummarySheetOwnKeyRejectedScreenshot() {
    AiSummarySheetOwnKeyRejectedPreview()
}
