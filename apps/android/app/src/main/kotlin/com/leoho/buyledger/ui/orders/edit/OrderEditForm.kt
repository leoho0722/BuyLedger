package com.leoho.buyledger.ui.orders.edit

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.platform.OrderPhotoReference
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditEditor
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditForm
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhase
import com.leoho.buyledger.ui.designsystem.BLFormMessage
import com.leoho.buyledger.ui.designsystem.BLFormSection
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId
import java.time.ZoneOffset

/**
 * 訂單表單的全部欄位
 *
 * 欄位都留在組成中，捲到畫面外時輸入中的文字與焦點不會消失
 *
 * @param editor 欄位的內容、選項與狀態
 * @param phase 目前的階段，不是編輯中時全部停用
 * @param isNewOrder 是否為新的訂單；開啟後直接輸入客戶名稱
 * @param isReferenceLoadFailed 主檔、開團或幣別是否讀取失敗
 * @param isPickerPresented 是否正在顯示選擇器
 * @param timeZone 顯示訂購日期的時區
 * @param contentPadding 避開標題列與系統列的距離
 * @param loadPhoto 讀取照片
 * @param onIntent 送出畫面的意圖
 * @param onDateClick 使用者要改訂購日期
 * @param onAddPhotos 使用者要加入照片
 * @param onPhotoClick 使用者點了照片，參數是第幾張
 */
@Composable
internal fun OrderEditFormContent(
    editor: OrderEditEditor,
    phase: OrderEditPhase,
    isNewOrder: Boolean,
    isReferenceLoadFailed: Boolean,
    isPickerPresented: Boolean,
    timeZone: ZoneId,
    contentPadding: PaddingValues,
    loadPhoto: suspend (OrderPhotoReference, Int) -> ImageBitmap?,
    onIntent: (OrderEditIntent) -> Unit,
    onDateClick: () -> Unit,
    onAddPhotos: () -> Unit,
    onPhotoClick: (Int) -> Unit,
) {
    val isEnabled = phase == OrderEditPhase.Editing
    val nameFocus = remember { FocusRequester() }
    if (isNewOrder) FocusOnFirstOpen(nameFocus)
    ReleaseFocus(isReleased = isPickerPresented || !isEnabled)
    Box(
        // 捲動的範圍不含標題列與系統列，捲進畫面的欄位才不會被它們蓋住
        modifier = Modifier.fillMaxSize().padding(contentPadding).verticalScroll(rememberScrollState()),
        contentAlignment = Alignment.TopCenter,
    ) {
        Column(
            modifier = Modifier
                .widthIn(max = LKSize.contentMax)
                .fillMaxWidth()
                .padding(start = LKSpacing.spacing16, end = LKSpacing.spacing16, bottom = LKSpacing.spacing24),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
        ) {
            if (isReferenceLoadFailed) {
                BLFormSection {
                    BLFormMessage(
                        text = stringResource(R.string.orders_lookup_message_options_load_failed),
                        actionLabel = stringResource(R.string.common_action_button_retry),
                        onAction = { onIntent(OrderEditIntent.RetryRequested) },
                    )
                }
            }
            BasicSection(editor, timeZone, nameFocus, isEnabled, onIntent, onDateClick)
            StatusSection(editor, isEnabled, onIntent)
            ReceivedAmountSection(editor, isEnabled, onIntent)
            CampaignSection(editor, isEnabled, onIntent)
            CostSection(editor.form, isEnabled, onIntent)
            SourceFeesSection(editor, isEnabled, onIntent)
            OtherCostsSection(editor, isEnabled, onIntent)
            OrderEditItemsSection(editor.form.items, editor.form.currencyCode, isEnabled, onIntent)
            NotesSection(editor.form.notes, isEnabled, onIntent)
            OrderEditPhotosSection(editor.photos, isEnabled, loadPhoto, onIntent, onAddPhotos, onPhotoClick)
            OriginalOrderSection(editor.originalDisplayId)
        }
    }
}

/**
 * 第一次開啟時把焦點放在客戶名稱；旋轉或還原之後不再要求，收起的鍵盤不會又出現
 *
 * @param focusRequester 客戶名稱的焦點
 */
@Composable
private fun FocusOnFirstOpen(focusRequester: FocusRequester) {
    var hasFocused by rememberSaveable { mutableStateOf(false) }
    LaunchedEffect(focusRequester) {
        if (!hasFocused) {
            hasFocused = true
            focusRequester.requestFocus()
        }
    }
}

/**
 * 開啟選擇器或不能編輯時放開焦點並收起鍵盤
 *
 * @param isReleased 是否要放開焦點
 */
@Composable
private fun ReleaseFocus(isReleased: Boolean) {
    val focusManager = LocalFocusManager.current
    LaunchedEffect(isReleased) { if (isReleased) focusManager.clearFocus() }
}

/** 是否有讀不懂的數字；欄位會顯示「—」，這時不能儲存，否則會寫回錯誤的金額 */
internal val OrderEditForm.hasUnreadableNumber: Boolean
    get() {
        val amounts = listOf(
            itemCost,
            domesticShipping,
            internationalShipping,
            foreignDomesticShipping,
            chargedAmount,
            cardlessDeductionAmount,
            cardlessSupplementAmount,
        )
        val numbers = amounts + items.flatMap { listOf(it.quantity, it.unitPrice) } +
            (sourceFees + otherFees).map { it.value }
        return numbers.any { it.value.toBigDecimalOrNull() == null }
    }

/** 主檔讀取失敗而且有兩筆費用的預覽 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun OrderEditFormContentPreview() {
    LKTheme {
        OrderEditFormContent(
            editor = sampleOrderEditEditor(),
            phase = OrderEditPhase.Editing,
            isNewOrder = false,
            isReferenceLoadFailed = true,
            isPickerPresented = false,
            timeZone = ZoneOffset.UTC,
            contentPadding = PaddingValues(),
            loadPhoto = { _, _ -> null },
            onIntent = {},
            onDateClick = {},
            onAddPhotos = {},
            onPhotoClick = {},
        )
    }
}
