package com.leoho.buyledger.ui.lookups

import androidx.annotation.StringRes
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.lookups.LookupAddForm
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLTextField
import com.leoho.buyledger.ui.designsystem.formRowPadding
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 只有名稱的表單：新增商品類別、對帳狀態與訂單來源，以及重新命名
 *
 * @param fieldLabel 名稱欄位的標題
 * @param message 欄位下方的說明
 * @param name 目前輸入的名稱
 * @param isEnabled 是否可以輸入，儲存中不行
 * @param problem 沒有存成功的原因；沒有時為 `null`
 * @param saveFailedId 儲存失敗的說明
 * @param onNameChange 使用者改了名稱
 */
@Composable
internal fun LookupNameForm(
    fieldLabel: String,
    message: String,
    name: String,
    isEnabled: Boolean,
    problem: LookupFormProblem?,
    @StringRes saveFailedId: Int,
    onNameChange: (String) -> Unit,
) {
    LookupNameSection(fieldLabel, name, isEnabled, onNameChange, footer = message)
    LookupProblemMessage(problem, saveFailedId)
}

/**
 * 主檔的名稱欄位；名稱照輸入的內容儲存，所以不自動校正也不自動大寫
 *
 * @param label 欄位的標題
 * @param name 目前輸入的名稱
 * @param isEnabled 是否可以輸入，儲存中不行
 * @param onNameChange 使用者改了名稱
 * @param footer 欄位下方的說明；沒有時為 `null`
 */
@Composable
internal fun LookupNameSection(
    label: String,
    name: String,
    isEnabled: Boolean,
    onNameChange: (String) -> Unit,
    footer: String? = null,
) {
    BLFormSection(footer = footer) {
        BLTextField(
            value = name,
            onValueChange = onNameChange,
            label = label,
            modifier = Modifier.formRowPadding(),
            keyboardOptions = KeyboardOptions(
                capitalization = KeyboardCapitalization.None,
                autoCorrectEnabled = false,
            ),
            enabled = isEnabled,
        )
    }
}

/**
 * 新增表單的外框
 *
 * @receiver 新增表單目前的內容
 * @param title 標題
 * @param submitLabel 送出按鈕的文字
 * @return 標題、送出與關閉
 */
internal fun LookupAddForm.toFrame(title: String, submitLabel: String): LookupFormFrame = LookupFormFrame(
    title = title,
    submitLabel = submitLabel,
    canSubmit = canSubmit,
    isSaving = isSaving,
    hasUnsavedChanges = hasUnsavedChanges,
    isDiscardConfirmationPresented = isDiscardConfirmationPresented,
)

/** 新增失敗的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun LookupNameFormPreview() {
    LKTheme {
        Column(
            modifier = Modifier.background(LKTheme.colors.bgCanvas).padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
        ) {
            LookupNameForm(
                fieldLabel = "類別名稱",
                message = "輸入新的商品類別名稱；不會自動套用到任何既有訂單。",
                name = "保養品",
                isEnabled = true,
                problem = LookupFormProblem.SAVE_FAILED,
                saveFailedId = R.string.orders_lookup_message_item_addition_failed,
                onNameChange = {},
            )
        }
    }
}
