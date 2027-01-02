package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import androidx.compose.ui.window.DialogProperties
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.overlay.TrackPresentation
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSpacing
import kotlinx.coroutines.flow.first

/**
 * 對話框的一個動作
 *
 * @property label 按鈕的文字
 * @property isDestructive 是否會刪除或捨棄內容，按鈕使用危險色
 * @property onClick 使用者點了按鈕；由呼叫端的狀態關閉對話框
 */
class BLDialogAction(
    val label: String,
    val isDestructive: Boolean = false,
    val onClick: () -> Unit,
)

/**
 * 需要使用者決定的對話框；返回鍵與點外側等於取消
 *
 * @param title 標題
 * @param message 說明，放不下時可以捲動
 * @param actions 一到兩個動作；兩個時和取消一起直向排列
 * @param cancelLabel 取消按鈕的文字
 * @param onCancel 使用者取消
 * @param dismissesOnClickOutside 點外側是否等於取消
 */
@Composable
fun BLConfirmDialog(
    title: String,
    message: String,
    actions: List<BLDialogAction>,
    cancelLabel: String,
    onCancel: () -> Unit,
    dismissesOnClickOutside: Boolean = true,
) {
    val cancelButton = @Composable { DialogButton(cancelLabel, LKTheme.colors.textSecondary, onCancel) }
    DialogFrame(
        title = title,
        onDismissRequest = onCancel,
        dismissesOnClickOutside = dismissesOnClickOutside,
        confirmButton = {
            if (actions.size == 1) {
                DialogActionButton(actions.single())
            } else {
                Column(horizontalAlignment = Alignment.End) {
                    actions.forEach { DialogActionButton(it) }
                    cancelButton()
                }
            }
        },
        dismissButton = cancelButton.takeIf { actions.size == 1 },
    ) { DialogMessage(message) }
}

/**
 * 只有說明的對話框，可以另外提供一個動作
 *
 * @param title 標題
 * @param message 說明，放不下時可以捲動
 * @param onDismiss 使用者關閉，包含返回鍵與點外側
 * @param dismissLabel 關閉按鈕的文字
 * @param action 另一個動作，例如前往設定；沒有時為 `null`
 */
@Composable
fun BLNoticeDialog(
    title: String,
    message: String,
    onDismiss: () -> Unit,
    dismissLabel: String = stringResource(R.string.orders_merge_label_ok),
    action: BLDialogAction? = null,
) {
    DialogFrame(
        title = title,
        onDismissRequest = onDismiss,
        confirmButton = {
            if (action == null) {
                DialogButton(dismissLabel, LKTheme.colors.brand, onDismiss)
            } else {
                DialogActionButton(action)
            }
        },
        dismissButton = action?.let { { DialogButton(dismissLabel, LKTheme.colors.textSecondary, onDismiss) } },
    ) { DialogMessage(message) }
}

/**
 * 輸入一段文字的對話框，開啟時自動聚焦；儲存中不能輸入也不能關閉
 *
 * @param title 標題
 * @param message 說明
 * @param value 輸入的文字
 * @param onValueChange 使用者改了文字
 * @param fieldLabel 輸入欄位的標題
 * @param submitLabel 送出按鈕的文字
 * @param canSubmit 是否可以送出
 * @param isSaving 是否正在儲存
 * @param errorMessage 儲存失敗的原因；沒有時為 `null`
 * @param onSubmit 使用者送出
 * @param onCancel 使用者取消
 */
@Composable
fun BLTextPromptDialog(
    title: String,
    message: String,
    value: String,
    onValueChange: (String) -> Unit,
    fieldLabel: String,
    submitLabel: String,
    canSubmit: Boolean,
    isSaving: Boolean,
    errorMessage: String?,
    onSubmit: () -> Unit,
    onCancel: () -> Unit,
) {
    val colors = LKTheme.colors
    DialogFrame(
        title = title,
        onDismissRequest = { if (!isSaving) onCancel() },
        confirmButton = {
            DialogButton(submitLabel, colors.brand, onSubmit, isEnabled = canSubmit && !isSaving)
        },
        dismissButton = {
            DialogButton(
                label = stringResource(R.string.common_action_cancel),
                color = colors.textSecondary,
                onClick = onCancel,
                isEnabled = !isSaving,
            )
        },
    ) {
        val focusRequester = remember { FocusRequester() }
        DialogMessage(message)
        BLTextField(
            value = value,
            onValueChange = onValueChange,
            label = fieldLabel,
            focusRequester = focusRequester,
            enabled = !isSaving,
            supportingText = errorMessage,
            isError = errorMessage != null,
        )
        FocusOnce(focusRequester)
    }
}

/**
 * 視窗可以輸入之後要求一次焦點；旋轉後由欄位自己還原，解鎖 App 之後不再要求
 *
 * @param focusRequester 要取得焦點的欄位
 */
@Composable
private fun FocusOnce(focusRequester: FocusRequester) {
    val windowInfo = LocalWindowInfo.current
    var hasRequested by rememberSaveable { mutableStateOf(false) }
    LaunchedEffect(focusRequester) {
        if (hasRequested) return@LaunchedEffect
        snapshotFlow { windowInfo.isWindowFocused }.first { it }
        hasRequested = true
        focusRequester.requestFocus()
    }
}

/**
 * 對話框的外框，外觀和 LeoKit 的 `LKDialog` 相同；顯示期間登記 [TrackPresentation]
 *
 * @param title 標題
 * @param onDismissRequest 返回鍵與點外側
 * @param confirmButton 右側的按鈕
 * @param dismissButton 左側的按鈕；沒有時為 `null`
 * @param dismissesOnClickOutside 點外側是否關閉
 * @param content 標題下方的內容，放不下時可以捲動；解鎖 App 之後位置不變
 */
@Composable
private fun DialogFrame(
    title: String,
    onDismissRequest: () -> Unit,
    confirmButton: @Composable () -> Unit,
    dismissButton: (@Composable () -> Unit)?,
    dismissesOnClickOutside: Boolean = true,
    content: @Composable () -> Unit,
) {
    TrackPresentation(isPresented = true)
    val savedContent = rememberSaveableStateHolder()
    AlertDialog(
        onDismissRequest = onDismissRequest,
        confirmButton = confirmButton,
        dismissButton = dismissButton,
        title = { Text(title, style = LKTheme.typography.title3) },
        text = {
            savedContent.WindowContent {
                Column(
                    modifier = Modifier.verticalScroll(rememberScrollState()),
                    verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
                ) { content() }
            }
        },
        shape = LKShapes.xl,
        containerColor = LKTheme.colors.bgElevated,
        titleContentColor = LKTheme.colors.textPrimary,
        textContentColor = LKTheme.colors.textSecondary,
        properties = DialogProperties(dismissOnClickOutside = dismissesOnClickOutside),
    )
}

/**
 * 對話框的說明
 *
 * @param message 說明
 */
@Composable
private fun DialogMessage(message: String) {
    Text(message, color = LKTheme.colors.textSecondary, style = LKTheme.typography.callout)
}

/**
 * 執行一個動作的按鈕
 *
 * @param action 按鈕的文字與動作
 */
@Composable
private fun DialogActionButton(action: BLDialogAction) {
    DialogButton(
        label = action.label,
        color = if (action.isDestructive) LKTheme.colors.danger else LKTheme.colors.brand,
        onClick = action.onClick,
    )
}

/**
 * 對話框的按鈕
 *
 * @param label 按鈕的文字
 * @param color 文字的顏色
 * @param onClick 使用者點了按鈕
 * @param isEnabled 是否可以點擊
 */
@Composable
internal fun DialogButton(
    label: String,
    color: Color,
    onClick: () -> Unit,
    isEnabled: Boolean = true,
) {
    TextButton(
        onClick = onClick,
        enabled = isEnabled,
        colors = ButtonDefaults.textButtonColors(
            contentColor = color,
            disabledContentColor = LKTheme.colors.textDisabled,
        ),
    ) { Text(label, textAlign = TextAlign.End, style = LKTheme.typography.label) }
}

/** 一個破壞性動作的預覽 */
@PreviewLightDark
@Composable
private fun BLConfirmDialogPreview() {
    LKTheme {
        BLConfirmDialog(
            title = "要刪除這筆訂單嗎？",
            message = "刪除之後無法復原。",
            actions = listOf(BLDialogAction("刪除", isDestructive = true) {}),
            cancelLabel = "取消",
            onCancel = {},
        )
    }
}

/** 三個動作的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun BLConfirmDialogStackedPreview() {
    LKTheme {
        BLConfirmDialog(
            title = "內容已經在其他地方修改",
            message = "要保留哪一份內容？",
            actions = listOf(BLDialogAction("使用我的修改") {}, BLDialogAction("重新載入", isDestructive = true) {}),
            cancelLabel = "繼續編輯",
            onCancel = {},
        )
    }
}

/** 有另一個動作的說明的預覽 */
@PreviewLightDark
@Composable
private fun BLNoticeDialogPreview() {
    LKTheme {
        BLNoticeDialog(
            title = "無法傳送提醒",
            message = "請在系統設定允許通知。",
            onDismiss = {},
            action = BLDialogAction("前往設定") {},
        )
    }
}

/** 儲存失敗的輸入對話框的預覽 */
@PreviewLightDark
@Composable
private fun BLTextPromptDialogPreview() {
    LKTheme {
        BLTextPromptDialog(
            title = "新增商品類別",
            message = "新增之後會自動選取。",
            value = "飾品",
            onValueChange = {},
            fieldLabel = "名稱",
            submitLabel = "新增",
            canSubmit = true,
            isSaving = false,
            errorMessage = "已經有相同的名稱",
            onSubmit = {},
            onCancel = {},
        )
    }
}
