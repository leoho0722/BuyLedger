package com.leoho.buyledger.ui.dashboard

import androidx.compose.runtime.Composable
import com.android.tools.screenshot.PreviewTest
import com.leoho.buyledger.testing.ScreenScreenshots
import com.leoho.buyledger.testing.TallScreenshots

/** 有訂單 */
@PreviewTest
@TallScreenshots
@Composable
private fun DashboardScreenScreenshot() {
    DashboardScreenPreview()
}

/** 還沒有訂單 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun DashboardScreenOnboardingScreenshot() {
    DashboardScreenOnboardingPreview()
}

/** 讀取中 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun DashboardScreenLoadingScreenshot() {
    DashboardScreenLoadingPreview()
}

/** 讀取失敗 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun DashboardScreenFailedScreenshot() {
    DashboardScreenFailedPreview()
}
