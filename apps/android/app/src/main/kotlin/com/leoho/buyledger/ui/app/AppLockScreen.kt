package com.leoho.buyledger.ui.app

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.PreviewFontScale
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.BiometryKind
import com.leoho.buyledger.shared.presentation.session.AppLockState
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.settings.unlockTitleId
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKButton
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * App 鎖定時取代主內容的畫面；解鎖前看不到也讀不到帳本的內容
 *
 * @param lock 裝置支援的辨識方式與驗證的進度
 * @param onUnlock 使用者要求再驗證一次
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun AppLockScreen(
    lock: AppLockState,
    onUnlock: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Box(
        modifier = modifier.fillMaxSize().background(LKTheme.colors.bgCanvas),
        contentAlignment = Alignment.Center,
    ) {
        Column(
            modifier = Modifier
                .verticalScroll(rememberScrollState())
                .safeDrawingPadding()
                .widthIn(max = LKSize.contentMax)
                .fillMaxWidth()
                .padding(LKSpacing.spacing32),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing20),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            LockExplanation(lock.isScreenLockMissing)
            if (lock.hasFailedAuthentication && !lock.isScreenLockMissing) {
                Text(
                    text = stringResource(R.string.settings_preference_message_authentication_completed_please),
                    modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite },
                    color = LKTheme.colors.dangerInk,
                    textAlign = TextAlign.Center,
                    style = LKTheme.typography.footnote,
                )
            }
            LKButton(
                label = stringResource(lock.biometryKind.unlockTitleId),
                onClick = onUnlock,
                enabled = !lock.isAuthenticating,
            )
        }
    }
}

/**
 * 鎖的圖示、標題與說明
 *
 * @param isScreenLockMissing 裝置是否沒有設定螢幕鎖定；是的話說明要先到系統設定開啟
 */
@Composable
private fun LockExplanation(isScreenLockMissing: Boolean) {
    Icon(
        imageVector = BLIcons.Lock,
        contentDescription = null,
        // 和下面的文字一起放大
        modifier = Modifier.size(LKSize.controlHMd * LocalDensity.current.fontScale),
        tint = LKTheme.colors.textSecondary,
    )
    Text(
        text = stringResource(R.string.settings_preference_label_app_locked),
        modifier = Modifier.semantics { heading() },
        color = LKTheme.colors.textPrimary,
        textAlign = TextAlign.Center,
        style = LKTheme.typography.title2,
    )
    Text(
        text = stringResource(
            if (isScreenLockMissing) {
                R.string.app_lock_message_screen_lock_required
            } else {
                R.string.settings_preference_message_complete_authentication_continue
            },
        ),
        // 按了解鎖之後才知道沒有設定，畫面只換了這段文字，所以要朗讀
        modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite },
        color = LKTheme.colors.textPrimary,
        textAlign = TextAlign.Center,
        style = LKTheme.typography.body,
    )
}

/** 鎖定中的預覽 */
@PreviewLightDark
@Composable
internal fun AppLockScreenPreview() {
    LKTheme { AppLockScreen(previewLock(hasFailedAuthentication = false), onUnlock = {}) }
}

/** 驗證沒有完成，依字級縮放的預覽 */
@PreviewFontScale
@Composable
internal fun AppLockScreenFailedPreview() {
    LKTheme { AppLockScreen(previewLock(hasFailedAuthentication = true), onUnlock = {}) }
}

/** 裝置沒有設定螢幕鎖定的預覽 */
@PreviewLightDark
@Composable
internal fun AppLockScreenMissingScreenLockPreview() {
    LKTheme {
        AppLockScreen(previewLock(hasFailedAuthentication = true, isScreenLockMissing = true), onUnlock = {})
    }
}

/**
 * 建立預覽用的鎖定狀態
 *
 * @param hasFailedAuthentication 上一次驗證是否沒有完成
 * @param isScreenLockMissing 沒有完成是不是因為裝置沒有設定螢幕鎖定
 * @return 支援指紋的裝置鎖住時的狀態
 */
private fun previewLock(hasFailedAuthentication: Boolean, isScreenLockMissing: Boolean = false): AppLockState =
    AppLockState(
        isEnabled = true,
        isLocked = true,
        isAuthenticating = false,
        hasFailedAuthentication = hasFailedAuthentication,
        isScreenLockMissing = isScreenLockMissing,
        biometryKind = BiometryKind.FINGERPRINT,
    )
