package com.leoho.buyledger.ui.launch

import androidx.compose.runtime.Composable
import com.android.tools.screenshot.PreviewTest
import com.leoho.buyledger.testing.ScreenScreenshots

/** 帳本毀損 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun LedgerFailureScreenDamagedScreenshot() {
    LedgerFailureScreenDamagedPreview()
}

/** 帳本讀不到 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun LedgerFailureScreenUnreadableScreenshot() {
    LedgerFailureScreenUnreadablePreview()
}

/** 連續多次在開啟帳本的途中結束 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun LedgerFailureScreenInterruptedScreenshot() {
    LedgerFailureScreenInterruptedPreview()
}

/** 帳本不見了 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun LedgerFailureScreenMissingScreenshot() {
    LedgerFailureScreenMissingPreview()
}

/** 帳本沒有更新完成 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun LedgerFailureScreenNotUpgradedScreenshot() {
    LedgerFailureScreenNotUpgradedPreview()
}

/** 帳本建立不了 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun LedgerFailureScreenNotCreatedScreenshot() {
    LedgerFailureScreenNotCreatedPreview()
}

/** 準備帳本 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun PreparingScreenScreenshot() {
    PreparingScreenPreview()
}

/** 要重新啟動 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun RelaunchRequiredScreenScreenshot() {
    RelaunchRequiredScreenPreview()
}

/** 偏好設定恢復成預設值之後的說明 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun SettingsResetNoticeScreenScreenshot() {
    SettingsResetNoticeScreenPreview()
}

/** 要不要收集紀錄的同意頁 */
@PreviewTest
@ScreenScreenshots
@Composable
private fun TelemetryConsentScreenScreenshot() {
    TelemetryConsentScreenPreview()
}
