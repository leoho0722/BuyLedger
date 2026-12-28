package com.leoho.buyledger.ui.designsystem

import androidx.compose.runtime.Composable
import com.android.tools.screenshot.PreviewTest
import com.leoho.buyledger.testing.ScreenScreenshots

/** 選擇清單 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun BLOptionPickerScreenshot() {
    BLOptionPickerPreview()
}

/** 表單的列 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun BLFormRowsScreenshot() {
    BLFormRowsPreview()
}

/** 名稱與值放不下時的換行 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun LabelValueLayoutScreenshot() {
    LabelValueLayoutPreview()
}

/** 控制項放在名稱右側或下方 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun LabelControlLayoutScreenshot() {
    LabelControlLayoutPreview()
}

/** 只有文字的按鈕 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun BLPlainButtonScreenshot() {
    BLPlainButtonPreview()
}

/** 狀態提示 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun BLStatusStripScreenshot() {
    BLStatusStripPreview()
}

/** 照片讀不到 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun UnavailablePhotoScreenshot() {
    UnavailablePhotoPreview()
}
