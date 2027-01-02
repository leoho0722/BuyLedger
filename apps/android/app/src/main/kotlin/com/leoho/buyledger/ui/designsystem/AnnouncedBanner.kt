package com.leoho.buyledger.ui.designsystem

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.semantics
import io.github.leoho0722.leokit.components.LKBanner
import io.github.leoho0722.leokit.components.LKBannerTone

/**
 * 操作的進度或結果，出現時由 TalkBack 朗讀
 *
 * `LKBanner` 的即時區域在內容改變時才通知 TalkBack；窗格出現時 Compose 就會送出帶有標題的通知
 *
 * 同一段文字要再朗讀一次時，由呼叫端以 `key` 讓它重新出現
 *
 * @param message 說明，也是朗讀的內容
 * @param tone 說明的語氣
 */
@Composable
fun AnnouncedBanner(message: String, tone: LKBannerTone) {
    LKBanner(message, Modifier.semantics { paneTitle = message }, tone = tone)
}
