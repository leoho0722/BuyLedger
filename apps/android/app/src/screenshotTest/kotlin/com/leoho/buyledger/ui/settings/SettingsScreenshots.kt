package com.leoho.buyledger.ui.settings

import androidx.compose.runtime.Composable
import com.android.tools.screenshot.PreviewTest
import com.leoho.buyledger.testing.TallScreenshots

/** 設定 */
@PreviewTest
@TallScreenshots
@Composable
private fun SettingsScreenScreenshot() {
    SettingsScreenPreview()
}

/** 從未取得模型選單的設定 */
@PreviewTest
@TallScreenshots
@Composable
private fun SettingsScreenModelsUnavailableScreenshot() {
    SettingsScreenModelsUnavailablePreview()
}

/** 輸入自填金鑰，已經存過一把而且清除失敗 */
@PreviewTest
@TallScreenshots
@Composable
private fun AiKeyFormScreenshot() {
    AiKeyFormPreview()
}
