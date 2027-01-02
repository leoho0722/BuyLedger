package com.leoho.buyledger.ui.orders.merge

import androidx.compose.runtime.Composable
import com.android.tools.screenshot.PreviewTest
import com.leoho.buyledger.testing.ScreenScreenshots
import com.leoho.buyledger.testing.TallScreenshots

/** 選擇要合併的訂單 */
@PreviewTest
@TallScreenshots
@Composable
private fun OrderMergeScreenScreenshot() {
    OrderMergeScreenPreview()
}

/** 沒有可以合併的訂單 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun OrderMergeScreenEmptyScreenshot() {
    OrderMergeScreenEmptyPreview()
}

/** 選擇要保留的照片 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun OrderMergePhotoPickerScreenshot() {
    OrderMergePhotoPickerPreview()
}
