package com.leoho.buyledger.ui.quote

import androidx.compose.runtime.Composable
import com.android.tools.screenshot.PreviewTest
import com.leoho.buyledger.testing.TallScreenshots

/** 試算結果 */
@PreviewTest
@TallScreenshots
@Composable
private fun QuoteScreenScreenshot() {
    QuoteScreenPreview()
}

/** 讀不到匯率 */
@PreviewTest
@TallScreenshots
@Composable
private fun QuoteScreenFailedScreenshot() {
    QuoteScreenFailedPreview()
}
