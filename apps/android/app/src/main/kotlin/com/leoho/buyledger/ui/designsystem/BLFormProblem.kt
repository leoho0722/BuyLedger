package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.text
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 表單不能送出或沒有存成功的原因，出現時捲動到看得到的位置並朗讀
 *
 * 沒有原因時也要放在表單裡，才會忘記上一次捲動到的原因
 *
 * @param message 原因；沒有時是 `null`，不顯示也不佔空間
 * @param modifier 套用在整個區塊的 modifier
 * @param isSpoken 出現時是否朗讀
 * @param actionLabel 可以採取的動作；沒有時為 `null`
 * @param onAction 使用者選了動作；不能使用時為 `null`，不顯示按鈕
 */
@Composable
fun BLFormProblem(
    message: String?,
    modifier: Modifier = Modifier,
    isSpoken: Boolean = true,
    actionLabel: String? = null,
    onAction: (() -> Unit)? = null,
) {
    val requester = remember { BringIntoViewRequester() }
    BringIntoViewOnChange(message, requester)
    if (message == null) return

    BLFormSection(modifier = modifier.bringIntoViewRequester(requester)) {
        Column(Modifier.fillMaxWidth()) {
            BLFormMessage(
                text = message,
                modifier = if (isSpoken) {
                    Modifier
                } else {
                    Modifier.clearAndSetSemantics { text = AnnotatedString(message) }
                },
            )
            if (actionLabel != null && onAction != null) {
                BLPlainButton(
                    label = actionLabel,
                    onClick = onAction,
                    modifier = Modifier.padding(
                        start = LKSpacing.spacing16,
                        end = LKSpacing.spacing16,
                        bottom = LKSpacing.spacing12,
                    ),
                )
            }
        }
    }
}

/**
 * 出現時，以及內容改變時，把元素捲動到看得到的位置；其他時候不影響使用者的捲動，旋轉或解鎖後重建畫面也不再捲動
 *
 * 內容消失時也要留在畫面裡：只在有內容時才放進來的話，系統終止行程前保存的紀錄會讓下一次相同的內容不捲動
 *
 * @param key 顯示的內容，用來分辨有沒有改變；沒有顯示時是 `null`
 * @param requesters 要看得到的元素；依序捲動，放不下時最後一個一定看得到
 */
@Composable
internal fun BringIntoViewOnChange(key: String?, vararg requesters: BringIntoViewRequester) {
    var shownKey by rememberSaveable { mutableStateOf<String?>(null) }
    LaunchedEffect(key) {
        if (key == shownKey) return@LaunchedEffect
        if (key == null) {
            shownKey = null
            return@LaunchedEffect
        }
        // 等新的內容排好位置
        withFrameNanos {}
        shownKey = key
        requesters.forEach { it.bringIntoView() }
    }
}

/** 只有原因與附上按鈕的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun BLFormProblemPreview() {
    LKTheme {
        Column(
            modifier = Modifier.background(LKTheme.colors.bgCanvas).padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
        ) {
            BLFormProblem("開團儲存失敗，請稍後再試。")
            BLFormProblem("內容已在別處修改。", actionLabel = "載入最新內容", onAction = {})
        }
    }
}
