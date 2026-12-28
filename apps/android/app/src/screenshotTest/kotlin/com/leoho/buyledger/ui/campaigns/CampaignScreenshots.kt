package com.leoho.buyledger.ui.campaigns

import androidx.compose.runtime.Composable
import com.android.tools.screenshot.PreviewTest
import com.leoho.buyledger.testing.ScreenScreenshots
import com.leoho.buyledger.testing.TallScreenshots

/** 列表 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun CampaignListScreenScreenshot() {
    CampaignListScreenPreview()
}

/** 還沒有開團 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun CampaignListScreenEmptyScreenshot() {
    CampaignListScreenEmptyPreview()
}

/** 列表讀取失敗 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun CampaignListScreenFailedScreenshot() {
    CampaignListScreenFailedPreview()
}

/** 詳情 */
@PreviewTest
@TallScreenshots
@Composable
private fun CampaignDetailScreenScreenshot() {
    CampaignDetailScreenPreview()
}

/** 詳情的訂單讀取失敗 */
@PreviewTest
@TallScreenshots
@Composable
private fun CampaignDetailScreenOrdersFailedScreenshot() {
    CampaignDetailScreenOrdersFailedPreview()
}

/** 詳情讀取失敗 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun CampaignDetailScreenFailedScreenshot() {
    CampaignDetailScreenFailedPreview()
}

/** 表單 */
@PreviewTest
@TallScreenshots
@Composable
private fun CampaignEditFormScreenScreenshot() {
    CampaignEditFormScreenPreview()
}

/** 表單有問題 */
@PreviewTest
@TallScreenshots
@Composable
private fun CampaignEditFormScreenProblemScreenshot() {
    CampaignEditFormScreenProblemPreview()
}

/** 表單讀取失敗 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun CampaignEditFormScreenFailedScreenshot() {
    CampaignEditFormScreenFailedPreview()
}
