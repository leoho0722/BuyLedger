package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.tooling.preview.PreviewLightDark
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * sheet 標題列右邊的動作
 *
 * @property label 按鈕的文字
 * @property isEnabled 是否可以點擊
 * @property onClick 使用者點了按鈕
 */
class BLSheetAction(
    val label: String,
    val isEnabled: Boolean,
    val onClick: () -> Unit,
)

/**
 * 由狀態決定是否顯示的 sheet
 *
 * [item] 變成 `null` 時以最後一份內容播完關閉動畫。使用者的操作只會呼叫 [onDismissRequest]，不會自行關閉；
 * 呼叫端收到之後可能不關閉時 (例如先詢問是否捨棄)，[isDismissBlocked] 要是 `true`，sheet 才不會先收起再出現；
 * 這時下滑與點外側不做事，要按關閉或返回鍵才會呼叫 [onDismissRequest]
 *
 * @param T 內容的型別
 * @param item 要顯示的內容；不顯示時為 `null`
 * @param title 由內容決定的標題
 * @param closeLabel 關閉按鈕朗讀的名稱
 * @param onDismissRequest 使用者按了關閉或返回鍵，或在沒有擋住時點外側或下滑
 * @param isDismissBlocked 是否擋住下滑與點外側，例如有還沒儲存的內容
 * @param isCloseEnabled 是否可以按關閉按鈕
 * @param confirm 由內容決定的右邊動作；沒有時為 `null`
 * @param isFullHeight 是否佔滿高度；`true` 時內容自己決定邊距與捲動，`false` 時有邊距而且可以捲動
 * @param content sheet 的內容
 */
@Composable
fun <T : Any> BLSheet(
    item: T?,
    title: (T) -> String,
    closeLabel: String,
    onDismissRequest: () -> Unit,
    isDismissBlocked: Boolean = false,
    isCloseEnabled: Boolean = true,
    confirm: ((T) -> BLSheetAction)? = null,
    isFullHeight: Boolean = false,
    content: @Composable ColumnScope.(T) -> Unit,
) {
    val savedContent = rememberSaveableStateHolder()
    var lastItem by remember { mutableStateOf<T?>(null) }
    SideEffect { if (item != null) lastItem = item }
    val shownItem = item ?: lastItem
    if (shownItem == null) {
        SideEffect { savedContent.clearWindowContent() }
        return
    }

    SheetContainer(
        savedContent = savedContent,
        isOpen = item != null,
        isDismissBlocked = isDismissBlocked,
        isFullHeight = isFullHeight,
        onDismissRequest = onDismissRequest,
        onHidden = { lastItem = null },
    ) {
        SheetHeader(
            title = title(shownItem),
            closeLabel = closeLabel,
            onClose = onDismissRequest,
            isCloseEnabled = isCloseEnabled,
            confirm = confirm?.invoke(shownItem),
        )
        if (isFullHeight) {
            Column(Modifier.fillMaxWidth().weight(1f)) { content(shownItem) }
        } else {
            ScrollingSheetContent(Modifier.weight(1f, fill = false)) { content(shownItem) }
        }
    }
}

/**
 * 高度隨內容、放不下時可以捲動的內容
 *
 * @param modifier 限制高度的 modifier
 * @param content sheet 的內容
 */
@Composable
private fun ScrollingSheetContent(modifier: Modifier, content: @Composable ColumnScope.() -> Unit) {
    Column(
        modifier = modifier
            .fillMaxWidth()
            .verticalScroll(rememberScrollState())
            .padding(
                start = LKSpacing.spacing20,
                top = LKSpacing.spacing8,
                end = LKSpacing.spacing20,
                bottom = LKSpacing.spacing24,
            ),
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
        content = content,
    )
}

/** sheet 裡的標題列與內容的預覽 */
@PreviewLightDark
@Composable
private fun BLSheetPreview() {
    LKTheme {
        Column {
            SheetHeader("編輯名稱", closeLabel = "取消", onClose = {}, confirm = BLSheetAction("儲存", true) {})
            ScrollingSheetContent(Modifier) { BLTextField("現金", onValueChange = {}, label = "名稱") }
        }
    }
}
