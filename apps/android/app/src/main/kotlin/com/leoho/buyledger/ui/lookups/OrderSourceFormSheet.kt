package com.leoho.buyledger.ui.lookups

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceEditForm
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceFeeRow
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceFormRejection
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementForm
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementIntent
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourcePaymentRow
import com.leoho.buyledger.ui.designsystem.BLActionRow
import com.leoho.buyledger.ui.designsystem.BLConfirmDialog
import com.leoho.buyledger.ui.designsystem.BLDialogAction
import com.leoho.buyledger.ui.designsystem.BLFormProblem
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLMenuRow
import com.leoho.buyledger.ui.format.joinNames
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 新增或編輯訂單來源的表單，以及改名撞到其他來源時的合併確認
 *
 * @param form 表單的內容；沒有時為 `null`
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun OrderSourceFormSheet(form: OrderSourceManagementForm?, onIntent: (OrderSourceManagementIntent) -> Unit) {
    val addTitle = stringResource(LookupListKind.ORDER_SOURCE.addFormTitleId)
    val addLabel = stringResource(R.string.orders_list_button_add)
    val editTitle = stringResource(LookupListKind.ORDER_SOURCE.editFormTitleId)
    val saveLabel = stringResource(R.string.orders_edit_button_save)
    LookupFormSheet(
        form = form,
        frameOf = { shownForm ->
            when (shownForm) {
                is OrderSourceManagementForm.Add -> shownForm.form.toFrame(addTitle, addLabel)

                is OrderSourceManagementForm.Edit -> LookupFormFrame(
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
            onSubmit = { onIntent(OrderSourceManagementIntent.SaveTapped) },
            onCancel = { onIntent(OrderSourceManagementIntent.CancelTapped) },
            onDiscardConfirm = { onIntent(OrderSourceManagementIntent.DiscardConfirmed) },
            onDiscardCancel = { onIntent(OrderSourceManagementIntent.DiscardCancelled) },
        ),
    ) { shownForm ->
        when (shownForm) {
            is OrderSourceManagementForm.Add -> LookupNameForm(
                fieldLabel = stringResource(LookupListKind.ORDER_SOURCE.nameFieldId),
                message = stringResource(LookupListKind.ORDER_SOURCE.addFormMessageId),
                name = shownForm.form.name,
                isEnabled = !shownForm.form.isSaving,
                problem = shownForm.form.problem,
                saveFailedId = R.string.orders_lookup_message_item_addition_failed,
                onNameChange = { onIntent(OrderSourceManagementIntent.NameChanged(it)) },
            )

            is OrderSourceManagementForm.Edit -> OrderSourceEditContent(shownForm.form, onIntent)
        }
    }
    if (form is OrderSourceManagementForm.Edit && form.form.isMergeConfirmationPresented) {
        OrderSourceMergeDialog(onIntent)
    }
}

/**
 * 編輯訂單來源的全部欄位：名稱、本身的費用、每個接受的付款方式與它的費用，最後是沒有存成功的原因
 *
 * @param form 表單的內容
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun OrderSourceEditContent(form: OrderSourceEditForm, onIntent: (OrderSourceManagementIntent) -> Unit) {
    val isEnabled = !form.isSaving
    val nameLabel = stringResource(LookupListKind.ORDER_SOURCE.nameFieldId)
    LookupNameSection(
        label = nameLabel,
        name = form.name,
        isEnabled = isEnabled,
        onNameChange = { onIntent(OrderSourceManagementIntent.NameChanged(it)) },
    )
    OrderSourceFeeSection(form.fees, form.canAddFee, isEnabled, onIntent)
    form.acceptedPaymentMethods.forEach { payment ->
        key(payment.paymentMethodName) { AcceptedPaymentMethodSection(payment, isEnabled, onIntent) }
    }
    AddPaymentMethodSection(isEnabled = isEnabled && form.canAddAcceptedPaymentMethod, onIntent = onIntent)
    BLFormProblem(form.rejection?.let { orderSourceRejectionText(it) })
    LookupProblemMessage(
        problem = form.problem,
        saveFailedId = R.string.orders_lookup_message_order_source_update_failed,
        onReload = { onIntent(OrderSourceManagementIntent.LoadLatestTapped) },
    )
}

/**
 * 訂單來源本身的費用
 *
 * @param fees 依加入順序的費用
 * @param canAddFee 是否還有可以加入的費用項目
 * @param isEnabled 是否可以編輯，儲存中不行
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun OrderSourceFeeSection(
    fees: List<OrderSourceFeeRow>,
    canAddFee: Boolean,
    isEnabled: Boolean,
    onIntent: (OrderSourceManagementIntent) -> Unit,
) {
    BLFormSection(
        title = stringResource(R.string.orders_lookup_label_order_source_fees),
        footer = stringResource(R.string.orders_lookup_message_fee_item_value_hint),
    ) {
        OrderSourceFeeRows(
            fees = fees,
            canAddFee = canAddFee,
            isEnabled = isEnabled,
            onAdd = { onIntent(OrderSourceManagementIntent.FeeAddTapped) },
            onSelect = { previous, selected ->
                onIntent(OrderSourceManagementIntent.FeeItemSelected(previous, selected))
            },
            onValueChange = { name, value -> onIntent(OrderSourceManagementIntent.FeeValueChanged(name, value)) },
            onRemove = { onIntent(OrderSourceManagementIntent.FeeRemoved(it)) },
        )
    }
}

/**
 * 一個接受的付款方式：改選、它的費用與移除
 *
 * @param payment 付款方式與它的費用
 * @param isEnabled 是否可以編輯，儲存中不行
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun AcceptedPaymentMethodSection(
    payment: OrderSourcePaymentRow,
    isEnabled: Boolean,
    onIntent: (OrderSourceManagementIntent) -> Unit,
) {
    val focusManager = LocalFocusManager.current
    val name = payment.paymentMethodName
    BLFormSection(title = name) {
        BLMenuRow(
            label = stringResource(R.string.orders_list_label_payment_method),
            options = payment.options,
            selected = name,
            displayName = { it },
            onSelect = { selected ->
                focusManager.clearFocus()
                onIntent(OrderSourceManagementIntent.PaymentMethodSelected(previous = name, selected = selected))
            },
            enabled = isEnabled,
        )
        OrderSourceFeeRows(
            fees = payment.fees,
            canAddFee = payment.canAddFee,
            isEnabled = isEnabled,
            onAdd = { onIntent(OrderSourceManagementIntent.PaymentFeeAddTapped(name)) },
            onSelect = { previous, selected ->
                onIntent(OrderSourceManagementIntent.PaymentFeeItemSelected(name, previous, selected))
            },
            onValueChange = { feeItemName, value ->
                onIntent(OrderSourceManagementIntent.PaymentFeeValueChanged(name, feeItemName, value))
            },
            onRemove = { onIntent(OrderSourceManagementIntent.PaymentFeeRemoved(name, it)) },
            paymentMethodName = name,
        )
        val deleteLabel = stringResource(R.string.common_action_button_delete)
        BLActionRow(
            label = deleteLabel,
            icon = BLIcons.Trash,
            onClick = {
                focusManager.clearFocus()
                onIntent(OrderSourceManagementIntent.PaymentMethodRemoved(name))
            },
            enabled = isEnabled,
            isDestructive = true,
            description = joinNames(listOf(name, deleteLabel)),
        )
    }
}

/**
 * 加入另一個接受的付款方式
 *
 * @param isEnabled 是否還有可以加入的付款方式，而且可以編輯
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun AddPaymentMethodSection(isEnabled: Boolean, onIntent: (OrderSourceManagementIntent) -> Unit) {
    BLFormSection {
        BLActionRow(
            label = stringResource(R.string.orders_lookup_label_add_accepted_payment_method),
            icon = LKIcons.Plus,
            onClick = { onIntent(OrderSourceManagementIntent.PaymentMethodAddTapped) },
            enabled = isEnabled,
        )
    }
}

/**
 * 業務規則不接受的原因
 *
 * @param rejection 不接受的原因
 * @return 說明哪一個項目不符合規則
 */
@Composable
private fun orderSourceRejectionText(rejection: OrderSourceFormRejection): String = when (rejection) {
    OrderSourceFormRejection.EmptyName -> stringResource(R.string.orders_lookup_message_order_source_name_required)

    OrderSourceFormRejection.NameAlreadyUsed -> stringResource(R.string.orders_lookup_message_order_source_name_exists)

    is OrderSourceFormRejection.FeeItemOnSourceAndPaymentMethod ->
        stringResource(R.string.orders_lookup_message_order_source_fee_on_both, rejection.feeItemName)

    is OrderSourceFormRejection.DuplicateFeeItem ->
        stringResource(R.string.orders_lookup_message_order_source_fee_duplicate, rejection.feeItemName)

    is OrderSourceFormRejection.DuplicateAcceptedPaymentMethod ->
        stringResource(R.string.orders_lookup_message_order_source_payment_duplicate, rejection.paymentMethodName)

    is OrderSourceFormRejection.UnknownFeeItem ->
        stringResource(R.string.orders_lookup_message_order_source_fee_unknown, rejection.feeItemName)

    is OrderSourceFormRejection.UnknownPaymentMethod ->
        stringResource(R.string.orders_lookup_message_order_source_payment_unknown, rejection.paymentMethodName)

    is OrderSourceFormRejection.InvalidFeeValue ->
        stringResource(R.string.orders_lookup_message_order_source_fee_invalid_value, rejection.feeItemName)
}

/**
 * 改名撞到其他訂單來源時的合併確認，疊在仍開著的表單上
 *
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun OrderSourceMergeDialog(onIntent: (OrderSourceManagementIntent) -> Unit) {
    BLConfirmDialog(
        title = stringResource(R.string.orders_lookup_label_order_source_merge_title),
        message = stringResource(R.string.orders_lookup_message_order_source_merge_notice),
        actions = listOf(
            BLDialogAction(
                label = stringResource(R.string.orders_lookup_label_merge_confirm),
                onClick = { onIntent(OrderSourceManagementIntent.MergeConfirmed) },
            ),
        ),
        cancelLabel = stringResource(R.string.common_action_cancel),
        onCancel = { onIntent(OrderSourceManagementIntent.MergeCancelled) },
    )
}

/** 費用、接受的付款方式與不接受的原因的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun OrderSourceFormSectionsPreview() {
    val fee = OrderSourceFeeRow("平台手續費", FeeCalculation.RATE, value = "5", options = listOf("平台手續費", "包材費"))
    LKTheme {
        Column(
            modifier = Modifier.background(LKTheme.colors.bgCanvas).padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
        ) {
            OrderSourceFeeSection(listOf(fee), canAddFee = true, isEnabled = true, onIntent = {})
            AcceptedPaymentMethodSection(
                payment = OrderSourcePaymentRow(
                    paymentMethodName = "信用卡",
                    options = listOf("信用卡", "無卡"),
                    fees = listOf(fee.copy(feeItemName = "包材費", calculation = FeeCalculation.FIXED_AMOUNT)),
                    canAddFee = false,
                ),
                isEnabled = true,
                onIntent = {},
            )
            AddPaymentMethodSection(isEnabled = true, onIntent = {})
            BLFormProblem(orderSourceRejectionText(OrderSourceFormRejection.FeeItemOnSourceAndPaymentMethod("包材費")))
            LookupProblemMessage(
                problem = LookupFormProblem.SAVE_FAILED,
                saveFailedId = R.string.orders_lookup_message_order_source_update_failed,
            )
        }
    }
}

/** 合併確認的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun OrderSourceMergeDialogPreview() {
    LKTheme { OrderSourceMergeDialog(onIntent = {}) }
}
