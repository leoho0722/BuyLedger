package com.leoho.buyledger.ui.orders.edit

import androidx.compose.runtime.Composable
import com.android.tools.screenshot.PreviewTest
import com.leoho.buyledger.testing.ScreenScreenshots
import com.leoho.buyledger.testing.TallScreenshots

/** 表單 */
@PreviewTest
@TallScreenshots
@Composable
private fun OrderEditScreenScreenshot() {
    OrderEditScreenPreview()
}

/** 訂單已經刪除 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun OrderEditScreenDeletedScreenshot() {
    OrderEditScreenDeletedPreview()
}

/** 讀取失敗 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun OrderEditScreenLoadFailedScreenshot() {
    OrderEditScreenLoadFailedPreview()
}

/** 其他視窗改過同一筆訂單 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun OrderEditConflictContentScreenshot() {
    OrderEditConflictContentPreview()
}
