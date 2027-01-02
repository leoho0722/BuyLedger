package com.leoho.buyledger.ui.orders.edit

import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.platform.OrderPhotoReference
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditContent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhase
import com.leoho.buyledger.ui.designsystem.BLCenteredContent
import com.leoho.buyledger.ui.designsystem.BLLoadFailure
import com.leoho.buyledger.ui.designsystem.BLPlainButton
import com.leoho.buyledger.ui.designsystem.BLScreen
import com.leoho.buyledger.ui.designsystem.BLScreenLeading
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKSpinner
import java.time.ZoneId
import java.time.ZoneOffset

/**
 * 訂單表單：依目前的階段顯示欄位、衝突或不能繼續的說明；確認框與通知由 [OrderEditDialogs] 顯示
 *
 * @param content 要顯示的內容
 * @param timeZone 顯示訂購日期的時區
 * @param loadPhoto 依最長邊的像素讀取照片，讀不到時回傳 `null`
 * @param onIntent 送出畫面的意圖
 * @param onDateClick 使用者要改訂購日期
 * @param onAddPhotos 使用者要加入照片
 * @param onPhotoClick 使用者點了照片，參數是第幾張
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun OrderEditScreen(
    content: OrderEditContent,
    timeZone: ZoneId,
    loadPhoto: suspend (OrderPhotoReference, Int) -> ImageBitmap?,
    onIntent: (OrderEditIntent) -> Unit,
    onDateClick: () -> Unit,
    onAddPhotos: () -> Unit,
    onPhotoClick: (Int) -> Unit,
    modifier: Modifier = Modifier,
) {
    val visible = lastOpenContent(content)
    BLScreen(
        title = stringResource(
            if (visible.isNewOrder) R.string.orders_list_label_new_order else R.string.orders_detail_label_edit_order,
        ),
        modifier = modifier,
        leading = closeButton(visible.phase) { onIntent(OrderEditIntent.CancelTapped) },
        actions = { SaveButton(visible) { onIntent(OrderEditIntent.SaveTapped) } },
    ) { padding ->
        when (val phase = visible.phase) {
            OrderEditPhase.Loading -> BLCenteredContent(padding) {
                LKSpinner(contentDescription = stringResource(R.string.common_action_label_loading))
            }

            is OrderEditPhase.Conflict -> OrderEditConflictContent(phase.fields, timeZone, padding, loadPhoto, onIntent)

            OrderEditPhase.LoadFailed,
            OrderEditPhase.Missing,
            OrderEditPhase.Deleted,
            OrderEditPhase.SourcesChanged,
            -> UnavailableOrder(phase, padding, onRetry = { onIntent(OrderEditIntent.RetryRequested) })

            // 由草稿發現訂單已經存好時，沒有欄位可以顯示就關閉
            OrderEditPhase.Editing,
            OrderEditPhase.Saving,
            OrderEditPhase.Saved,
            OrderEditPhase.Closed,
            -> visible.editor?.let { editor ->
                OrderEditFormContent(
                    editor = editor,
                    phase = phase,
                    isNewOrder = visible.isNewOrder,
                    isReferenceLoadFailed = visible.isReferenceLoadFailed,
                    isPickerPresented = visible.presentedPicker != null,
                    timeZone = timeZone,
                    contentPadding = padding,
                    loadPhoto = loadPhoto,
                    onIntent = onIntent,
                    onDateClick = onDateClick,
                    onAddPhotos = onAddPhotos,
                    onPhotoClick = onPhotoClick,
                )
            }
        }
    }
    if (content.phase == OrderEditPhase.Editing) OrderEditPickers(content, onIntent)
}

/**
 * 關閉動畫播完之前維持關閉前的內容，不會閃回另一個階段
 *
 * @param content 目前的內容
 * @return 要顯示的內容
 */
@Composable
private fun lastOpenContent(content: OrderEditContent): OrderEditContent {
    var lastOpen by remember { mutableStateOf(content) }
    SideEffect { if (content.phase != OrderEditPhase.Closed) lastOpen = content }
    return if (content.phase == OrderEditPhase.Closed) lastOpen else content
}

/** 這個階段是否有儲存按鈕 */
private val OrderEditPhase.hasSaveButton: Boolean
    get() = when (this) {
        OrderEditPhase.Loading,
        OrderEditPhase.Editing,
        OrderEditPhase.Saving,
        OrderEditPhase.Saved,
        OrderEditPhase.Closed,
        -> true

        is OrderEditPhase.Conflict,
        OrderEditPhase.LoadFailed,
        OrderEditPhase.Missing,
        OrderEditPhase.Deleted,
        OrderEditPhase.SourcesChanged,
        -> false
    }

/**
 * 決定標題列左邊的關閉按鈕；衝突時使用者要在兩個選擇裡選一個，所以沒有
 *
 * @param phase 目前的階段
 * @param onClick 使用者點了關閉
 * @return 標題列左邊的內容
 */
@Composable
private fun closeButton(phase: OrderEditPhase, onClick: () -> Unit): BLScreenLeading {
    if (phase is OrderEditPhase.Conflict) return BLScreenLeading.None
    return BLScreenLeading.Close(
        label = stringResource(
            if (phase.hasSaveButton) R.string.common_action_cancel else R.string.common_action_label_close,
        ),
        isEnabled = phase != OrderEditPhase.Saving && phase != OrderEditPhase.Saved,
        onClick = onClick,
    )
}

/**
 * 標題列右邊的儲存按鈕；不能編輯的階段沒有
 *
 * @param content 要顯示的內容
 * @param onClick 使用者點了儲存
 */
@Composable
private fun SaveButton(content: OrderEditContent, onClick: () -> Unit) {
    if (!content.phase.hasSaveButton) return
    val editor = content.editor
    BLPlainButton(
        label = stringResource(R.string.orders_edit_button_save),
        onClick = onClick,
        enabled = content.phase == OrderEditPhase.Editing &&
            editor != null && editor.flags.canSave && !editor.form.hasUnreadableNumber,
    )
}

/**
 * 不能顯示表單的說明；讀取失敗時可以重試，其他只能關閉
 *
 * @param phase 目前的階段
 * @param contentPadding 避開標題列與系統列的距離
 * @param onRetry 重新讀取
 */
@Composable
private fun UnavailableOrder(
    phase: OrderEditPhase,
    contentPadding: PaddingValues,
    onRetry: () -> Unit,
) {
    val (titleId, messageId) = when (phase) {
        OrderEditPhase.Missing ->
            R.string.common_ui_label_unable_load to R.string.common_general_message_item_already_removed

        OrderEditPhase.Deleted ->
            R.string.common_general_label_change_not_saved to R.string.orders_general_message_order_no_longer_exists

        OrderEditPhase.SourcesChanged ->
            R.string.common_general_label_change_not_saved to R.string.orders_edit_message_merge_sources_changed

        else -> R.string.common_ui_label_unable_load to R.string.common_general_message_content_not_opened
    }
    BLCenteredContent(contentPadding) {
        BLLoadFailure(
            title = stringResource(titleId),
            message = stringResource(messageId),
            onRetry = onRetry.takeIf { phase == OrderEditPhase.LoadFailed },
            modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite },
        )
    }
}

/** 編輯中的預覽 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun OrderEditScreenPreview() {
    OrderEditScreenSample(sampleOrderEditContent(OrderEditPhase.Editing))
}

/** 訂單已經不在的預覽 */
@PreviewLightDark
@Composable
internal fun OrderEditScreenDeletedPreview() {
    OrderEditScreenSample(sampleOrderEditContent(OrderEditPhase.Deleted))
}

/** 還沒讀到內容的預覽 */
@PreviewLightDark
@Composable
internal fun OrderEditScreenLoadFailedPreview() {
    OrderEditScreenSample(sampleOrderEditContent(OrderEditPhase.LoadFailed))
}

/**
 * 沒有作用的表單畫面，照片一律讀不到
 *
 * @param content 要顯示的內容
 */
@Composable
private fun OrderEditScreenSample(content: OrderEditContent) {
    LKTheme {
        OrderEditScreen(
            content = content,
            timeZone = ZoneOffset.UTC,
            loadPhoto = { _, _ -> null },
            onIntent = {},
            onDateClick = {},
            onAddPhotos = {},
            onPhotoClick = {},
        )
    }
}
