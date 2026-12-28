package com.leoho.buyledger.ui.customers

import androidx.compose.runtime.Composable
import com.android.tools.screenshot.PreviewTest
import com.leoho.buyledger.testing.ScreenScreenshots

/** 有客戶 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun CustomersScreenScreenshot() {
    CustomersScreenPreview()
}

/** 還沒有客戶 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun CustomersScreenEmptyScreenshot() {
    CustomersScreenEmptyPreview()
}

/** 讀取失敗 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun CustomersScreenFailedScreenshot() {
    CustomersScreenFailedPreview()
}
