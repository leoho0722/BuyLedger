package com.leoho.buyledger.ui.lookups

import androidx.compose.runtime.Composable
import com.android.tools.screenshot.PreviewTest
import com.leoho.buyledger.testing.ScreenScreenshots
import com.leoho.buyledger.testing.TallScreenshots

/** 入口 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun LookupManagementScreenScreenshot() {
    LookupManagementScreenPreview()
}

/** 清單 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun LookupListScreenScreenshot() {
    LookupListScreenPreview()
}

/** 清單是空的 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun LookupListScreenEmptyScreenshot() {
    LookupListScreenEmptyPreview()
}

/** 清單讀取失敗 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun LookupListScreenFailedScreenshot() {
    LookupListScreenFailedPreview()
}

/** 費用項目 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun FeeItemsScreenScreenshot() {
    FeeItemsScreenPreview()
}

/** 付款方式 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun PaymentMethodsScreenScreenshot() {
    PaymentMethodsScreenPreview()
}

/** 訂單來源 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun OrderSourcesScreenScreenshot() {
    OrderSourcesScreenPreview()
}

/** 只有名稱的表單 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun LookupNameFormScreenshot() {
    LookupNameFormPreview()
}

/** 費用項目的表單 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun FeeItemFieldsScreenshot() {
    FeeItemFieldsPreview()
}

/** 付款方式的表單 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun PaymentMethodFieldsScreenshot() {
    PaymentMethodFieldsPreview()
}

/** 訂單來源的表單 */
@PreviewTest
@TallScreenshots
@Composable
private fun OrderSourceFormSectionsScreenshot() {
    OrderSourceFormSectionsPreview()
}
