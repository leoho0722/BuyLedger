@file:OptIn(ExperimentalMaterial3Api::class)

package com.leoho.buyledger.ui.designsystem

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.BottomSheetDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.SheetValue
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.SaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.ui.overlay.TrackPresentation
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.tokens.LKOpacity
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import kotlinx.coroutines.delay
import kotlin.time.Duration.Companion.milliseconds

/** 使用者收起 sheet 之後，呼叫端沒有關閉時重新顯示的等待時間 */
private val reopenDelay = 500.milliseconds

/**
 * [BLSheet] 與 [BLOptionPicker] 共用的 sheet，外觀和 LeoKit 的 `LKSheet` 相同
 *
 * 顯示期間登記 [TrackPresentation]；使用者要求關閉時只回報，由呼叫端決定要不要關閉
 *
 * @param savedContent 內容的捲動位置，由 sheet 外的 `rememberSaveableStateHolder` 建立，見 [WindowContent]
 * @param isOpen 是否要顯示；`false` 時播完關閉動畫才呼叫 [onHidden]
 * @param isDismissBlocked 是否擋住下滑與點外側；擋住時不做事也不回報，只有返回鍵與內容裡的按鈕可以要求關閉
 * @param isFullHeight 是否佔滿高度
 * @param onDismissRequest 使用者要求關閉
 * @param onHidden 關閉動畫播完，可以移除
 * @param content 把手下方的內容
 */
@Composable
internal fun SheetContainer(
    savedContent: SaveableStateHolder,
    isOpen: Boolean,
    isDismissBlocked: Boolean,
    isFullHeight: Boolean,
    onDismissRequest: () -> Unit,
    onHidden: () -> Unit,
    content: @Composable ColumnScope.() -> Unit,
) {
    TrackPresentation(isPresented = true)
    val isHideBlocked by rememberUpdatedState(isOpen && isDismissBlocked)
    val sheetState = rememberModalBottomSheetState(
        skipPartiallyExpanded = true,
        // 要一直是同一個函式，換了就會建立新的狀態
        confirmValueChange = remember { { target: SheetValue -> target != SheetValue.Hidden || !isHideBlocked } },
    )
    var hideCount by remember { mutableIntStateOf(0) }

    LaunchedEffect(isOpen) {
        if (!isOpen) {
            sheetState.hide()
            onHidden()
        } else if (sheetState.hasExpandedState && sheetState.targetValue == SheetValue.Hidden) {
            // 關閉的途中又要顯示；第一次顯示由 `ModalBottomSheet` 自己播放
            sheetState.show()
        }
    }
    LaunchedEffect(hideCount) {
        if (hideCount == 0) return@LaunchedEffect
        delay(reopenDelay)
        sheetState.show()
    }

    ModalBottomSheet(
        onDismissRequest = {
            // 使用者已經收起
            if (isOpen) {
                hideCount++
                onDismissRequest()
            } else {
                onHidden()
            }
        },
        sheetState = sheetState,
        sheetGesturesEnabled = isOpen,
        shape = LKShapes.xlTop,
        containerColor = LKTheme.colors.bgElevated,
        contentColor = LKTheme.colors.textPrimary,
        scrimColor = LKTheme.colors.bgScrim,
        dragHandle = {
            BottomSheetDefaults.DragHandle(
                color = LKTheme.colors.textSecondary.copy(alpha = LKOpacity.opacityDisabled),
            )
        },
    ) {
        // 在 sheet 收起之前就回報，呼叫端不關閉時不會閃動
        BackHandler(enabled = isOpen, onBack = onDismissRequest)
        savedContent.WindowContent {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .then(if (isFullHeight) Modifier.fillMaxHeight() else Modifier)
                    .dismissKeyboardOnScroll(),
                content = content,
            )
        }
    }
}

/**
 * sheet 的標題列：左邊關閉、中間標題、右邊的動作；大字級的標題移到下一行
 *
 * @param title 標題
 * @param closeLabel 關閉按鈕朗讀的名稱
 * @param onClose 使用者點了關閉
 * @param isCloseEnabled 是否可以關閉
 * @param confirm 右邊的動作；沒有時為 `null`
 */
@Composable
internal fun SheetHeader(
    title: String,
    closeLabel: String,
    onClose: () -> Unit,
    isCloseEnabled: Boolean = true,
    confirm: BLSheetAction? = null,
) {
    val isStacked = usesStackedLayout()
    Column(Modifier.fillMaxWidth().padding(horizontal = LKSpacing.spacing8)) {
        Row(
            horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            BLIconButton(LKIcons.Close, closeLabel, onClose, enabled = isCloseEnabled)
            if (isStacked) Spacer(Modifier.weight(1f)) else SheetTitle(title, TextAlign.Center, Modifier.weight(1f))
            if (confirm == null) {
                // 和關閉按鈕相同的寬度，標題才會在正中間
                Spacer(Modifier.size(LKSize.tapMinAndroid))
            } else {
                BLPlainButton(
                    label = confirm.label,
                    onClick = confirm.onClick,
                    enabled = confirm.isEnabled,
                )
            }
        }
        if (isStacked) SheetTitle(title, TextAlign.Start, Modifier.padding(LKSpacing.spacing12))
    }
}

/**
 * sheet 的標題
 *
 * @param title 標題，放不下時換行
 * @param alignment 對齊的一側
 * @param modifier 套用在標題的 modifier
 */
@Composable
private fun SheetTitle(
    title: String,
    alignment: TextAlign,
    modifier: Modifier,
) {
    Text(
        text = title,
        modifier = modifier.semantics { heading() },
        color = LKTheme.colors.textPrimary,
        textAlign = alignment,
        style = LKTheme.typography.headline,
    )
}

/** 標題列的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun SheetHeaderPreview() {
    LKTheme {
        SheetHeader(
            title = "編輯付款方式",
            closeLabel = "取消",
            onClose = {},
            confirm = BLSheetAction("儲存", isEnabled = true, onClick = {}),
        )
    }
}
