package com.leoho.buyledger.ui.orders.list

import androidx.compose.runtime.Composable
import com.android.tools.screenshot.PreviewTest
import com.leoho.buyledger.testing.ScreenScreenshots
import com.leoho.buyledger.testing.TallScreenshots

/** 有訂單 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun OrdersScreenScreenshot() {
    OrdersScreenPreview()
}

/** 選取訂單 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun OrdersScreenSelectingScreenshot() {
    OrdersScreenSelectingPreview()
}

/** 還沒有訂單 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun OrdersScreenEmptyScreenshot() {
    OrdersScreenEmptyPreview()
}

/** 讀取中 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun OrdersScreenLoadingScreenshot() {
    OrdersScreenLoadingPreview()
}

/** 讀取失敗 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun OrdersScreenFailedScreenshot() {
    OrdersScreenFailedPreview()
}

/** 篩選 */
@PreviewTest
@TallScreenshots
@Composable
private fun OrderFilterSheetScreenshot() {
    OrderFilterSheetPreview()
}

/** 選擇類別 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun OrderCategoryGridScreenshot() {
    OrderCategoryGridPreview()
}
