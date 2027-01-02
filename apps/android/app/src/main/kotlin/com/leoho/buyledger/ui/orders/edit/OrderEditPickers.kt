package com.leoho.buyledger.ui.orders.edit

import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.lookups.LookupAddForm
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditAddOption
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditContent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditEditor
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditOptionKind
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhase
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPicker
import com.leoho.buyledger.ui.components.BLPaymentMethodEditor
import com.leoho.buyledger.ui.components.CurrencyPicker
import com.leoho.buyledger.ui.designsystem.BLConfirmDialog
import com.leoho.buyledger.ui.designsystem.BLDialogAction
import com.leoho.buyledger.ui.designsystem.BLOptionPicker
import com.leoho.buyledger.ui.designsystem.BLSheet
import com.leoho.buyledger.ui.designsystem.BLSheetAction
import com.leoho.buyledger.ui.designsystem.BLTextPromptDialog
import com.leoho.buyledger.ui.designsystem.OptionAddition
import com.leoho.buyledger.ui.designsystem.OptionEmptyState
import com.leoho.buyledger.ui.designsystem.OptionSelection
import io.github.leoho0722.leokit.LKTheme

/**
 * 目前開啟的選擇器，以及從選擇器新增選項的表單
 *
 * @param content 表單的內容
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun OrderEditPickers(content: OrderEditContent, onIntent: (OrderEditIntent) -> Unit) {
    val editor = content.editor ?: return
    when (content.presentedPicker) {
        OrderEditPicker.ORDER_SOURCE -> OrderSourcePicker(editor, onIntent)

        OrderEditPicker.CATEGORY -> CategoryPicker(editor, onIntent)

        OrderEditPicker.PAYMENT_METHOD -> PaymentMethodPicker(editor, onIntent)

        OrderEditPicker.RECONCILIATION_STATUS -> ReconciliationStatusPicker(editor, onIntent)

        OrderEditPicker.CAMPAIGN -> CampaignPicker(editor, onIntent)

        OrderEditPicker.CURRENCY -> CurrencyPicker(
            title = stringResource(R.string.orders_edit_label_select_currency),
            currencyCodes = editor.options.currencyCodes,
            selectedCode = editor.form.currencyCode,
            onSelect = { onIntent(OrderEditIntent.CurrencySelected(it)) },
            onDismissRequest = { onIntent(OrderEditIntent.PickerDismissed) },
        )

        OrderEditPicker.FEE_ITEM -> FeeItemPicker(editor, onIntent)

        null -> Unit
    }
    AddOptionForm(content.addOption, onIntent)
}

/**
 * 選擇訂單來源
 *
 * @param editor 選項與目前的選擇
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun OrderSourcePicker(editor: OrderEditEditor, onIntent: (OrderEditIntent) -> Unit) {
    NamePicker(
        title = stringResource(R.string.orders_edit_label_select_order_source),
        names = editor.options.orderSources,
        selection = OptionSelection.Single(editor.form.orderSource) {
            onIntent(OrderEditIntent.OrderSourceSelected(it))
        },
        emptyState = OptionEmptyState(
            title = stringResource(R.string.orders_edit_label_no_sources),
            message = stringResource(R.string.orders_edit_message_add_first_order_source),
        ),
        onIntent = onIntent,
        additionKind = OrderEditOptionKind.ORDER_SOURCE,
    )
}

/**
 * 選擇商品類別；確認合併時可以複選
 *
 * @param editor 選項與目前的選擇
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun CategoryPicker(editor: OrderEditEditor, onIntent: (OrderEditIntent) -> Unit) {
    val categories = editor.form.categories
    NamePicker(
        title = stringResource(R.string.orders_list_label_category1),
        names = editor.options.categories,
        selection = if (editor.flags.isMergeContext) {
            OptionSelection.Multiple(
                selected = categories.toSet(),
                onToggle = { onIntent(OrderEditIntent.CategoryToggled(it)) },
                onDone = { onIntent(OrderEditIntent.PickerDismissed) },
            )
        } else {
            OptionSelection.Single(categories.firstOrNull()) { onIntent(OrderEditIntent.CategorySelected(it)) }
        },
        emptyState = OptionEmptyState(
            title = stringResource(R.string.orders_edit_label_no_categories),
            message = stringResource(R.string.orders_edit_message_add_first_category),
        ),
        onIntent = onIntent,
        additionKind = OrderEditOptionKind.CATEGORY,
    )
}

/**
 * 選擇付款方式
 *
 * @param editor 目前的訂單來源接受的付款方式與目前的選擇
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun PaymentMethodPicker(editor: OrderEditEditor, onIntent: (OrderEditIntent) -> Unit) {
    NamePicker(
        title = stringResource(R.string.orders_list_label_select_payment_method),
        names = editor.options.paymentMethods,
        selection = OptionSelection.Single(editor.form.paymentMethod) {
            onIntent(OrderEditIntent.PaymentMethodSelected(it))
        },
        emptyState = OptionEmptyState(
            title = stringResource(R.string.orders_edit_label_no_payment_methods),
            message = stringResource(R.string.orders_edit_message_add_first_payment_method),
        ),
        onIntent = onIntent,
        additionKind = OrderEditOptionKind.PAYMENT_METHOD,
    )
}

/**
 * 選擇對帳狀態
 *
 * @param editor 選項與目前的選擇
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun ReconciliationStatusPicker(editor: OrderEditEditor, onIntent: (OrderEditIntent) -> Unit) {
    NamePicker(
        title = stringResource(R.string.orders_edit_label_reconciliation_status2),
        names = editor.options.reconciliationStatuses,
        selection = OptionSelection.Single(editor.form.reconciliationStatus) {
            onIntent(OrderEditIntent.ReconciliationStatusSelected(it))
        },
        emptyState = OptionEmptyState(
            title = stringResource(R.string.orders_edit_label_no_reconciliation_statuses),
            message = stringResource(R.string.orders_edit_message_add_first_reconciliation),
        ),
        onIntent = onIntent,
        additionKind = OrderEditOptionKind.RECONCILIATION_STATUS,
    )
}

/**
 * 複選開團，只在確認合併時使用
 *
 * @param editor 選項與目前的選擇
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun CampaignPicker(editor: OrderEditEditor, onIntent: (OrderEditIntent) -> Unit) {
    NamePicker(
        title = stringResource(R.string.orders_edit_label_select_campaigns),
        names = editor.options.campaigns,
        selection = OptionSelection.Multiple(
            selected = editor.form.campaignNames.toSet(),
            onToggle = { onIntent(OrderEditIntent.CampaignToggled(it)) },
            onDone = { onIntent(OrderEditIntent.PickerDismissed) },
        ),
        emptyState = OptionEmptyState(
            title = stringResource(R.string.orders_edit_label_no_campaigns),
            message = stringResource(R.string.orders_edit_message_create_campaign_campaigns),
        ),
        onIntent = onIntent,
    )
}

/**
 * 選擇要加入的費用項目；已經在訂單上的不會列出，所以沒有目前的選擇
 *
 * @param editor 可以加入的費用項目
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun FeeItemPicker(editor: OrderEditEditor, onIntent: (OrderEditIntent) -> Unit) {
    NamePicker(
        title = stringResource(R.string.orders_lookup_label_fee_item),
        names = editor.options.feeItems,
        selection = OptionSelection.Single(selected = null) { onIntent(OrderEditIntent.FeeItemSelected(it)) },
        emptyState = OptionEmptyState(
            title = stringResource(R.string.orders_edit_label_no_fee_items),
            message = stringResource(R.string.orders_edit_message_no_addable_fee_items),
        ),
        onIntent = onIntent,
    )
}

/**
 * 以名稱選擇的選擇器；選定後由 Store 關閉
 *
 * @param title 標題
 * @param names 可以選擇的名稱
 * @param selection 選擇的方式與目前的選擇
 * @param emptyState 沒有選項時的說明
 * @param onIntent 送出畫面的意圖
 * @param additionKind 可以新增的選項種類；不能新增時為 `null`
 */
@Composable
private fun NamePicker(
    title: String,
    names: List<String>,
    selection: OptionSelection<String>,
    emptyState: OptionEmptyState,
    onIntent: (OrderEditIntent) -> Unit,
    additionKind: OrderEditOptionKind? = null,
) {
    BLOptionPicker(
        title = title,
        options = names,
        displayName = { it },
        selection = selection,
        emptyState = emptyState,
        onDismissRequest = { onIntent(OrderEditIntent.PickerDismissed) },
        addition = additionKind?.let { kind ->
            OptionAddition(stringResource(kind.texts.actionId)) { onIntent(OrderEditIntent.AddOptionTapped(kind)) }
        },
    )
}

/**
 * 新增選項的表單使用的文字
 *
 * @property actionId 選擇器裡的新增按鈕
 * @property titleId 表單的標題
 * @property messageId 表單的說明
 * @property fieldId 名稱欄位的標題
 * @property failureId 沒有新增時的說明
 */
private class AddOptionTexts(
    val actionId: Int,
    val titleId: Int,
    val messageId: Int,
    val fieldId: Int,
    val failureId: Int,
)

/** 這種選項的新增表單使用的文字 */
private val OrderEditOptionKind.texts: AddOptionTexts
    get() = when (this) {
        OrderEditOptionKind.ORDER_SOURCE -> AddOptionTexts(
            actionId = R.string.orders_edit_label_add_source,
            titleId = R.string.orders_edit_label_add_order_source,
            messageId = R.string.orders_edit_message_enter_new_order_source,
            fieldId = R.string.orders_edit_label_source_name,
            failureId = R.string.orders_general_message_order_source_addition_failed,
        )

        OrderEditOptionKind.CATEGORY -> AddOptionTexts(
            actionId = R.string.orders_edit_label_add_category,
            titleId = R.string.orders_edit_label_add_item_category,
            messageId = R.string.orders_edit_message_enter_new_item_category,
            fieldId = R.string.orders_edit_label_category_name,
            failureId = R.string.orders_general_message_category_addition_failed,
        )

        OrderEditOptionKind.PAYMENT_METHOD -> AddOptionTexts(
            actionId = R.string.orders_edit_label_add_payment_method,
            titleId = R.string.orders_edit_label_add_payment_method,
            messageId = R.string.orders_edit_message_enter_new_payment_method,
            fieldId = R.string.orders_detail_label_payment_method_name,
            failureId = R.string.orders_general_message_payment_method_addition_failed,
        )

        OrderEditOptionKind.RECONCILIATION_STATUS -> AddOptionTexts(
            actionId = R.string.orders_edit_label_add_status,
            titleId = R.string.orders_edit_label_add_status,
            messageId = R.string.orders_edit_message_enter_new_reconciliation,
            fieldId = R.string.orders_edit_label_reconciliation_status_name,
            failureId = R.string.orders_general_message_reconciliation_status_addition_failed,
        )
    }

/**
 * 新增選項的表單；付款方式另外有分類，使用 sheet，其他只輸入名稱
 *
 * @param addOption 輸入中的選項；沒有開啟時為 `null`
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun AddOptionForm(addOption: OrderEditAddOption?, onIntent: (OrderEditIntent) -> Unit) {
    AddPaymentMethodSheet(
        form = addOption?.takeIf { it.kind == OrderEditOptionKind.PAYMENT_METHOD }?.form,
        onIntent = onIntent,
    )
    if (addOption == null || addOption.kind == OrderEditOptionKind.PAYMENT_METHOD) return
    val texts = addOption.kind.texts
    val form = addOption.form
    BLTextPromptDialog(
        title = stringResource(texts.titleId),
        message = stringResource(texts.messageId),
        value = form.name,
        onValueChange = { onIntent(OrderEditIntent.AddOptionNameChanged(it)) },
        fieldLabel = stringResource(texts.fieldId),
        submitLabel = stringResource(R.string.orders_list_button_add),
        canSubmit = form.canSubmit,
        isSaving = form.isSaving,
        errorMessage = if (form.problem == null) null else stringResource(texts.failureId),
        onSubmit = { onIntent(OrderEditIntent.AddOptionSubmitted) },
        // 只有一個名稱，取消時不再詢問
        onCancel = { onIntent(OrderEditIntent.AddOptionLeft) },
    )
}

/**
 * 新增付款方式的 sheet；有輸入時先詢問才關閉
 *
 * @param form 輸入中的內容；沒有開啟時為 `null`
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun AddPaymentMethodSheet(form: LookupAddForm?, onIntent: (OrderEditIntent) -> Unit) {
    val texts = OrderEditOptionKind.PAYMENT_METHOD.texts
    val title = stringResource(texts.titleId)
    val submitLabel = stringResource(R.string.orders_list_button_add)
    BLSheet(
        item = form,
        title = { title },
        closeLabel = stringResource(R.string.common_action_cancel),
        onDismissRequest = { onIntent(OrderEditIntent.AddOptionCancelTapped) },
        isDismissBlocked = form != null && (form.isSaving || form.hasUnsavedChanges),
        isCloseEnabled = form?.isSaving != true,
        confirm = {
            BLSheetAction(submitLabel, isEnabled = it.canSubmit) { onIntent(OrderEditIntent.AddOptionSubmitted) }
        },
    ) { shown ->
        Text(
            text = stringResource(texts.messageId),
            color = LKTheme.colors.textSecondary,
            style = LKTheme.typography.subhead,
        )
        BLPaymentMethodEditor(
            name = shown.name,
            isCardless = shown.isCardless,
            isBankTransfer = shown.isBankTransfer,
            isEnabled = !shown.isSaving,
            errorMessage = if (shown.problem == null) null else stringResource(texts.failureId),
            onNameChange = { onIntent(OrderEditIntent.AddOptionNameChanged(it)) },
            onCardlessChange = { onIntent(OrderEditIntent.AddOptionCardlessChanged(it)) },
            onBankTransferChange = { onIntent(OrderEditIntent.AddOptionBankTransferChanged(it)) },
        )
    }
    if (form?.isDiscardConfirmationPresented == true) {
        val discardLabel = stringResource(R.string.orders_list_label_discard_changes)
        BLConfirmDialog(
            title = discardLabel,
            message = stringResource(R.string.common_ui_message_payment_method_has),
            actions = listOf(
                BLDialogAction(discardLabel, isDestructive = true) {
                    onIntent(OrderEditIntent.AddOptionDiscardConfirmed)
                },
            ),
            cancelLabel = stringResource(R.string.orders_list_label_keep_editing),
            onCancel = { onIntent(OrderEditIntent.AddOptionDiscardCancelled) },
        )
    }
}

/** 選擇訂單來源的預覽 */
@PreviewLightDark
@Composable
private fun OrderEditPickersPreview() {
    LKTheme {
        OrderEditPickers(
            content = sampleOrderEditContent(OrderEditPhase.Editing)
                .copy(presentedPicker = OrderEditPicker.ORDER_SOURCE),
            onIntent = {},
        )
    }
}
