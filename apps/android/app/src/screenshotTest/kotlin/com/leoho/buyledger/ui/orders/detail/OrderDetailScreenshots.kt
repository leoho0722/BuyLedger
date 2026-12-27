package com.leoho.buyledger.ui.orders.detail

import androidx.compose.runtime.Composable
import com.android.tools.screenshot.PreviewTest
import com.leoho.buyledger.testing.ScreenScreenshots
import com.leoho.buyledger.testing.TallScreenshots

/** 有內容 */
@PreviewTest
@TallScreenshots
@Composable
private fun OrderDetailScreenScreenshot() {
    OrderDetailScreenPreview()
}

/** 讀取失敗 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun OrderDetailScreenFailedScreenshot() {
    OrderDetailScreenFailedPreview()
}
