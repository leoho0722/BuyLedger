package com.leoho.buyledger.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLTextField
import com.leoho.buyledger.ui.designsystem.BLToggleRow
import com.leoho.buyledger.ui.designsystem.formRowPadding
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 付款方式的欄位：名稱與兩個分類開關；標題、送出與捨棄確認由呼叫端以 `BLSheet` 與 `BLConfirmDialog` 組成
 *
 * @param name 名稱
 * @param isCardless 是否是無卡類
 * @param isBankTransfer 是否是銀行匯款類
 * @param isEnabled 是否可以編輯，儲存中不行
 * @param errorMessage 沒有存成功的原因，接在名稱下方；沒有時為 `null`
 * @param onNameChange 使用者改了名稱
 * @param onCardlessChange 使用者切換了無卡類
 * @param onBankTransferChange 使用者切換了銀行匯款類
 * @param modifier 套用在全部欄位外層的 modifier
 */
@Composable
fun BLPaymentMethodEditor(
    name: String,
    isCardless: Boolean,
    isBankTransfer: Boolean,
    isEnabled: Boolean,
    errorMessage: String?,
    onNameChange: (String) -> Unit,
    onCardlessChange: (Boolean) -> Unit,
    onBankTransferChange: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16)) {
        BLFormSection {
            BLTextField(
                value = name,
                onValueChange = onNameChange,
                label = stringResource(R.string.orders_detail_label_payment_method_name),
                modifier = Modifier.formRowPadding(),
                keyboardOptions = KeyboardOptions(
                    capitalization = KeyboardCapitalization.None,
                    autoCorrectEnabled = false,
                ),
                enabled = isEnabled,
                supportingText = errorMessage,
                isError = errorMessage != null,
            )
        }
        BLFormSection(footer = stringResource(R.string.common_ui_message_when_enabled_orders)) {
            BLToggleRow(
                label = stringResource(R.string.common_ui_label_mark_as_cardless),
                isOn = isCardless,
                onChange = onCardlessChange,
                enabled = isEnabled,
            )
        }
        BLFormSection(footer = stringResource(R.string.common_ui_message_when_enabled_orders_using)) {
            BLToggleRow(
                label = stringResource(R.string.common_ui_label_mark_as_bank),
                isOn = isBankTransfer,
                onChange = onBankTransferChange,
                enabled = isEnabled,
            )
        }
    }
}

/** 名稱重複的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun BLPaymentMethodEditorPreview() {
    LKTheme {
        BLPaymentMethodEditor(
            name = "銀行匯款",
            isCardless = false,
            isBankTransfer = true,
            isEnabled = true,
            errorMessage = "已經有相同的名稱",
            onNameChange = {},
            onCardlessChange = {},
            onBankTransferChange = {},
            modifier = Modifier.background(LKTheme.colors.bgCanvas).padding(LKSpacing.spacing16),
        )
    }
}
