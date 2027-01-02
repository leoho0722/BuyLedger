package com.leoho.buyledger.ui.lookups

import androidx.annotation.StringRes
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodManagementForm
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodManagementIntent
import com.leoho.buyledger.ui.components.BLPaymentMethodEditor
import com.leoho.buyledger.ui.designsystem.BLConfirmDialog
import com.leoho.buyledger.ui.designsystem.BLDialogAction
import com.leoho.buyledger.ui.format.formatCount
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 新增或編輯付款方式的表單，以及分類改變時的更正確認
 *
 * @param form 表單的內容；沒有時為 `null`
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun PaymentMethodFormSheet(
    form: PaymentMethodManagementForm?,
    onIntent: (PaymentMethodManagementIntent) -> Unit,
) {
    val addTitle = stringResource(LookupListKind.PAYMENT_METHOD.addFormTitleId)
    val addLabel = stringResource(R.string.orders_list_button_add)
    val editTitle = stringResource(LookupListKind.PAYMENT_METHOD.editFormTitleId)
    val saveLabel = stringResource(R.string.orders_edit_button_save)
    LookupFormSheet(
        form = form,
        frameOf = { shownForm ->
            when (shownForm) {
                is PaymentMethodManagementForm.Add -> shownForm.form.toFrame(addTitle, addLabel)

                is PaymentMethodManagementForm.Edit -> LookupFormFrame(
                    title = editTitle,
                    submitLabel = saveLabel,
                    canSubmit = shownForm.form.canSubmit,
                    isSaving = shownForm.form.isSaving,
                    hasUnsavedChanges = shownForm.form.hasUnsavedChanges,
                    isDiscardConfirmationPresented = shownForm.form.isDiscardConfirmationPresented,
                )
            }
        },
        actions = LookupFormActions(
            onSubmit = { onIntent(PaymentMethodManagementIntent.SaveTapped) },
            onCancel = { onIntent(PaymentMethodManagementIntent.CancelTapped) },
            onDiscardConfirm = { onIntent(PaymentMethodManagementIntent.DiscardConfirmed) },
            onDiscardCancel = { onIntent(PaymentMethodManagementIntent.DiscardCancelled) },
        ),
        discardMessage = stringResource(R.string.common_ui_message_payment_method_has),
    ) { shownForm ->
        when (shownForm) {
            is PaymentMethodManagementForm.Add -> PaymentMethodFields(
                message = stringResource(LookupListKind.PAYMENT_METHOD.addFormMessageId),
                name = shownForm.form.name,
                isCardless = shownForm.form.isCardless,
                isBankTransfer = shownForm.form.isBankTransfer,
                isEnabled = !shownForm.form.isSaving,
                problem = shownForm.form.problem,
                saveFailedId = R.string.orders_lookup_message_item_addition_failed,
                onReload = null,
                onIntent = onIntent,
            )

            is PaymentMethodManagementForm.Edit -> PaymentMethodFields(
                message = stringResource(R.string.orders_lookup_message_edit_name_tags),
                name = shownForm.form.name,
                isCardless = shownForm.form.isCardless,
                isBankTransfer = shownForm.form.isBankTransfer,
                isEnabled = !shownForm.form.isSaving,
                problem = shownForm.form.problem,
                saveFailedId = R.string.orders_lookup_message_payment_method_update_failed,
                onReload = { onIntent(PaymentMethodManagementIntent.LoadLatestTapped) },
                onIntent = onIntent,
            )
        }
    }
    val correction = (form as? PaymentMethodManagementForm.Edit)?.form?.correction
    if (correction != null) PaymentMethodCorrectionDialog(correction.affectedOrderCount, onIntent)
}

/**
 * 說明、付款方式的欄位與沒有存成功的原因
 *
 * @param message 欄位上方的說明
 * @param name 目前輸入的名稱
 * @param isCardless 是否是無卡類
 * @param isBankTransfer 是否是銀行匯款類
 * @param isEnabled 是否可以編輯，儲存中不行
 * @param problem 沒有存成功的原因；沒有時為 `null`
 * @param saveFailedId 儲存失敗的說明
 * @param onReload 載入最新的內容；新增時為 `null`
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun PaymentMethodFields(
    message: String,
    name: String,
    isCardless: Boolean,
    isBankTransfer: Boolean,
    isEnabled: Boolean,
    problem: LookupFormProblem?,
    @StringRes saveFailedId: Int,
    onReload: (() -> Unit)?,
    onIntent: (PaymentMethodManagementIntent) -> Unit,
) {
    Text(
        text = message,
        modifier = Modifier.fillMaxWidth().padding(horizontal = LKSpacing.spacing16),
        color = LKTheme.colors.textSecondary,
        style = LKTheme.typography.footnote,
    )
    BLPaymentMethodEditor(
        name = name,
        isCardless = isCardless,
        isBankTransfer = isBankTransfer,
        isEnabled = isEnabled,
        // 原因和其他主檔的表單相同，顯示在欄位下方並附重新載入的按鈕
        errorMessage = null,
        onNameChange = { onIntent(PaymentMethodManagementIntent.NameChanged(it)) },
        onCardlessChange = { onIntent(PaymentMethodManagementIntent.CardlessChanged(it)) },
        onBankTransferChange = { onIntent(PaymentMethodManagementIntent.BankTransferChanged(it)) },
    )
    LookupProblemMessage(problem, saveFailedId, onReload)
}

/**
 * 分類改變時會重算既有訂單的確認；點外側不關閉，避免誤觸後以為已經更正
 *
 * @param affectedOrderCount 會重算的訂單筆數
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun PaymentMethodCorrectionDialog(affectedOrderCount: Int, onIntent: (PaymentMethodManagementIntent) -> Unit) {
    BLConfirmDialog(
        title = stringResource(R.string.orders_lookup_label_correct_payment_method),
        message = pluralStringResource(
            R.plurals.orders_lookup_message_confirm_recalculate_notice,
            affectedOrderCount,
            formatCount(affectedOrderCount),
        ),
        actions = listOf(
            BLDialogAction(
                label = stringResource(R.string.orders_detail_label_confirm_correction),
                isDestructive = true,
                onClick = { onIntent(PaymentMethodManagementIntent.CorrectionConfirmed) },
            ),
        ),
        cancelLabel = stringResource(R.string.common_action_cancel),
        onCancel = { onIntent(PaymentMethodManagementIntent.CorrectionCancelled) },
        dismissesOnClickOutside = false,
    )
}

/** 編輯時內容在別處改過的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun PaymentMethodFieldsPreview() {
    LKTheme {
        Column(
            modifier = Modifier.background(LKTheme.colors.bgCanvas).padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
        ) {
            PaymentMethodFields(
                message = "修改名稱與分類；變更名稱會一併更新引用此付款方式的訂單。",
                name = "銀行轉帳",
                isCardless = false,
                isBankTransfer = true,
                isEnabled = true,
                problem = LookupFormProblem.CHANGED_ELSEWHERE,
                saveFailedId = R.string.orders_lookup_message_payment_method_update_failed,
                onReload = {},
                onIntent = {},
            )
        }
    }
}

/** 更正確認的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun PaymentMethodCorrectionDialogPreview() {
    LKTheme { PaymentMethodCorrectionDialog(affectedOrderCount = 3, onIntent = {}) }
}
