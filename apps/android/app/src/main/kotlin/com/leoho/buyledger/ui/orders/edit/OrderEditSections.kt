package com.leoho.buyledger.ui.orders.edit

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.autofill.ContentType
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.disabled
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditAmountField
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditEditor
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditForm
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditNumber
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPicker
import com.leoho.buyledger.ui.components.titleId
import com.leoho.buyledger.ui.designsystem.BLDatePickerDialog
import com.leoho.buyledger.ui.designsystem.BLFormMessage
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLMenuRow
import com.leoho.buyledger.ui.designsystem.BLNumberRow
import com.leoho.buyledger.ui.designsystem.BLSelectionRow
import com.leoho.buyledger.ui.designsystem.BLTextField
import com.leoho.buyledger.ui.designsystem.BLTimePickerDialog
import com.leoho.buyledger.ui.designsystem.BLValueRow
import com.leoho.buyledger.ui.designsystem.LabelControlLayout
import com.leoho.buyledger.ui.designsystem.formRowPadding
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.currencyName
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatDate
import com.leoho.buyledger.ui.format.joinNames
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKSegmentedControl
import io.github.leoho0722.leokit.tokens.LKOpacity
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId
import java.time.ZoneOffset

/** 備註至少顯示的行數 */
private const val MIN_NOTES_LINES = 3

/** 備註最多顯示的行數，超過時在欄位裡捲動 */
private const val MAX_NOTES_LINES = 8

/** 沒有歸到任何開團時，共用模組使用的名稱 */
private const val UNASSIGNED_CAMPAIGN = ""

/**
 * 客戶名稱、訂單來源、商品類別與訂購日期
 *
 * @param editor 欄位的內容與狀態
 * @param timeZone 顯示訂購日期的時區
 * @param nameFocus 客戶名稱的焦點
 * @param isEnabled 是否可以編輯
 * @param onIntent 送出畫面的意圖
 * @param onDateClick 使用者要改訂購日期
 */
@Composable
internal fun BasicSection(
    editor: OrderEditEditor,
    timeZone: ZoneId,
    nameFocus: FocusRequester,
    isEnabled: Boolean,
    onIntent: (OrderEditIntent) -> Unit,
    onDateClick: () -> Unit,
) {
    val form = editor.form
    val timestamp = stringResource(
        R.string.orders_edit_label_order_date_timestamp,
        formatDate(form.dateEpochMillis, DateStyle.FULL_TIMESTAMP, timeZone, currentLocale),
    )
    val requirement = stringResource(R.string.orders_edit_message_basic_fields_required)
    BLFormSection(
        title = stringResource(R.string.orders_edit_label_basic_information),
        footer = if (editor.flags.hasRequiredFields) timestamp else "$timestamp\n$requirement",
    ) {
        BLTextField(
            value = form.customerName,
            onValueChange = { onIntent(OrderEditIntent.CustomerNameChanged(it)) },
            label = stringResource(R.string.orders_list_label_customer_name),
            modifier = Modifier.formRowPadding(),
            focusRequester = nameFocus,
            enabled = isEnabled,
            contentType = ContentType.PersonFullName,
        )
        BLSelectionRow(
            label = stringResource(R.string.orders_detail_label_order_source),
            value = form.orderSource.ifEmpty { null },
            placeholder = stringResource(R.string.orders_edit_label_select_source),
            onClick = { onIntent(OrderEditIntent.PickerOpened(OrderEditPicker.ORDER_SOURCE)) },
            enabled = isEnabled,
        )
        BLSelectionRow(
            label = stringResource(R.string.orders_list_label_item_category),
            value = joinNames(form.categories).ifEmpty { null },
            placeholder = stringResource(R.string.orders_edit_label_select_categories),
            onClick = { onIntent(OrderEditIntent.PickerOpened(OrderEditPicker.CATEGORY)) },
            enabled = isEnabled,
        )
        OrderDateRow(form.dateEpochMillis, timeZone, isEnabled, onDateClick)
    }
}

/** 訂購日期正在選擇的部分 */
internal enum class OrderDateStep {

    /** 年月日 */
    DATE,

    /** 時與分，選好日期之後接著顯示 */
    TIME,
}

/**
 * 訂購日期；點選時收起鍵盤
 *
 * @param epochMillis 目前的訂購日期
 * @param timeZone 顯示日期的時區
 * @param isEnabled 是否可以編輯
 * @param onClick 使用者點了這一列
 */
@Composable
private fun OrderDateRow(
    epochMillis: Long,
    timeZone: ZoneId,
    isEnabled: Boolean,
    onClick: () -> Unit,
) {
    val focusManager = LocalFocusManager.current
    BLSelectionRow(
        label = stringResource(R.string.orders_edit_label_order_date),
        value = formatDate(epochMillis, DateStyle.DATE_TIME, timeZone, currentLocale),
        placeholder = "",
        onClick = {
            focusManager.clearFocus()
            onClick()
        },
        enabled = isEnabled,
    )
}

/**
 * 選擇訂購日期的對話框；先選日期再選時間，選時間時取消會保留已經選好的日期
 *
 * @param step 正在選擇的部分；沒有時為 `null`
 * @param epochMillis 目前的訂購日期
 * @param timeZone 選擇日期的時區
 * @param onIntent 送出畫面的意圖
 * @param onStepChange 換到另一個部分；選完或取消時參數是 `null`
 */
@Composable
internal fun OrderDateDialogs(
    step: OrderDateStep?,
    epochMillis: Long,
    timeZone: ZoneId,
    onIntent: (OrderEditIntent) -> Unit,
    onStepChange: (OrderDateStep?) -> Unit,
) {
    when (step) {
        OrderDateStep.DATE -> BLDatePickerDialog(
            epochMillis = epochMillis,
            timeZone = timeZone,
            onPick = {
                onIntent(OrderEditIntent.DateChanged(it))
                onStepChange(OrderDateStep.TIME)
            },
            onDismiss = { onStepChange(null) },
        )

        OrderDateStep.TIME -> BLTimePickerDialog(
            epochMillis = epochMillis,
            timeZone = timeZone,
            onPick = {
                onIntent(OrderEditIntent.DateChanged(it))
                onStepChange(null)
            },
            onDismiss = { onStepChange(null) },
        )

        null -> Unit
    }
}

/**
 * 訂單狀態、幣別、付款方式與對帳狀態
 *
 * @param editor 欄位的內容、選項與狀態
 * @param isEnabled 是否可以編輯
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun StatusSection(
    editor: OrderEditEditor,
    isEnabled: Boolean,
    onIntent: (OrderEditIntent) -> Unit,
) {
    val form = editor.form
    val statusTitles = OrderStatus.entries.associateWith { stringResource(it.titleId) }
    BLFormSection(title = stringResource(R.string.orders_edit_label_status_currency)) {
        BLMenuRow(
            label = stringResource(R.string.orders_list_label_status),
            options = editor.options.statuses.map { it.status },
            selected = form.status,
            displayName = { statusTitles.getValue(it) },
            onSelect = { onIntent(OrderEditIntent.StatusSelected(it)) },
            enabled = isEnabled,
        )
        BLSelectionRow(
            label = stringResource(R.string.orders_edit_label_currency),
            value = currencyName(form.currencyCode, currentLocale),
            placeholder = "",
            onClick = { onIntent(OrderEditIntent.PickerOpened(OrderEditPicker.CURRENCY)) },
            modifier = Modifier.semantics { stateDescription = form.currencyCode },
            enabled = isEnabled,
        )
        BLSelectionRow(
            label = stringResource(R.string.orders_list_label_payment_method),
            value = form.paymentMethod.ifEmpty { null },
            placeholder = stringResource(
                if (editor.flags.isPaymentMethodSelectable) {
                    R.string.orders_edit_label_please_select
                } else {
                    R.string.orders_edit_label_select_order_source_first
                },
            ),
            onClick = { onIntent(OrderEditIntent.PickerOpened(OrderEditPicker.PAYMENT_METHOD)) },
            enabled = isEnabled && editor.flags.isPaymentMethodSelectable,
        )
        if (editor.flags.showsReconciliationStatus) {
            BLSelectionRow(
                label = stringResource(R.string.orders_edit_label_reconciliation_status),
                value = form.reconciliationStatus.ifEmpty { null },
                placeholder = stringResource(R.string.orders_edit_label_reconciliation_status2),
                onClick = { onIntent(OrderEditIntent.PickerOpened(OrderEditPicker.RECONCILIATION_STATUS)) },
                enabled = isEnabled,
            )
        }
    }
}

/**
 * 客戶實付，以及無卡的折抵與補款；折抵超過實付金額的提示在說明下方
 *
 * @param editor 欄位的內容與狀態
 * @param isEnabled 是否可以編輯
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun ReceivedAmountSection(
    editor: OrderEditEditor,
    isEnabled: Boolean,
    onIntent: (OrderEditIntent) -> Unit,
) {
    val form = editor.form
    val isCardless = editor.flags.isCardless
    Column {
        BLFormSection(
            title = stringResource(R.string.orders_edit_label_received_amount_nt),
            footer = if (isCardless) stringResource(R.string.orders_edit_message_only_cardless_payment) else null,
        ) {
            AmountRow(
                label = stringResource(R.string.orders_edit_label_customer_payment),
                field = OrderEditAmountField.CHARGED_AMOUNT,
                number = form.chargedAmount,
                isEnabled = isEnabled,
                onIntent = onIntent,
            )
            if (isCardless) {
                AmountRow(
                    label = stringResource(R.string.orders_detail_label_cardless_deduction),
                    field = OrderEditAmountField.CARDLESS_DEDUCTION,
                    number = form.cardlessDeductionAmount,
                    isEnabled = isEnabled,
                    onIntent = onIntent,
                )
                AmountRow(
                    label = stringResource(R.string.orders_detail_label_cardless_topup),
                    field = OrderEditAmountField.CARDLESS_SUPPLEMENT,
                    number = form.cardlessSupplementAmount,
                    isEnabled = isEnabled,
                    onIntent = onIntent,
                )
            }
        }
        if (editor.flags.isCardlessDeductionExceeded) {
            BLFormMessage(stringResource(R.string.orders_edit_message_cardless_deduction_cannot))
        }
    }
}

/**
 * 開團與收款狀態；確認合併時可以同時屬於兩個開團，所以改用複選
 *
 * @param editor 欄位的內容、選項與狀態
 * @param isEnabled 是否可以編輯
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun CampaignSection(
    editor: OrderEditEditor,
    isEnabled: Boolean,
    onIntent: (OrderEditIntent) -> Unit,
) {
    val form = editor.form
    val label = stringResource(R.string.orders_detail_title_campaigns)
    val unassignedLabel = stringResource(R.string.orders_detail_label_unassigned)
    BLFormSection(title = stringResource(R.string.orders_edit_label_campaigns_payments)) {
        if (editor.flags.isMergeContext) {
            BLSelectionRow(
                label = label,
                value = joinNames(form.campaignNames).ifEmpty { null },
                placeholder = unassignedLabel,
                onClick = { onIntent(OrderEditIntent.PickerOpened(OrderEditPicker.CAMPAIGN)) },
                enabled = isEnabled,
            )
        } else {
            BLMenuRow(
                label = label,
                options = listOf(UNASSIGNED_CAMPAIGN) + editor.options.campaigns,
                selected = form.campaignNames.firstOrNull() ?: UNASSIGNED_CAMPAIGN,
                displayName = { it.ifEmpty { unassignedLabel } },
                onSelect = { onIntent(OrderEditIntent.CampaignSelected(it)) },
                enabled = isEnabled,
            )
        }
        ReceiptStatusRow(form.paymentReceiptStatus, isEnabled, onIntent)
    }
}

/**
 * 收款狀態的分段控制
 *
 * @param selected 目前的收款狀態
 * @param isEnabled 是否可以編輯
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun ReceiptStatusRow(
    selected: PaymentReceiptStatus,
    isEnabled: Boolean,
    onIntent: (OrderEditIntent) -> Unit,
) {
    val label = stringResource(R.string.orders_edit_label_payment_status)
    val statuses = PaymentReceiptStatus.entries

    LabelControlLayout(
        label = {
            // 由分段控制朗讀
            Text(
                text = label,
                modifier = Modifier.clearAndSetSemantics {},
                color = LKTheme.colors.textPrimary,
                style = LKTheme.typography.body,
            )
        },
        control = {
            // 元件自己的寬度會讓文字斷成兩行，所以占滿外層給的寬度
            LKSegmentedControl(
                labels = statuses.map { stringResource(it.titleId) },
                selectedIndex = statuses.indexOf(selected),
                onSelect = { if (isEnabled) onIntent(OrderEditIntent.ReceiptStatusSelected(statuses[it])) },
                modifier = Modifier.disabledAppearance(isDisabled = !isEnabled),
                contentDescription = label,
                fullWidth = true,
            )
        },
        modifier = Modifier.fillMaxWidth().formRowPadding(),
    )
}

/**
 * 讓沒有停用狀態的 LeoKit 元件看起來是停用的；呼叫端要自己忽略操作
 *
 * 停用的語意只加在外層，元件裡的按鈕與選項有自己的朗讀節點，仍會朗讀成可以操作
 *
 * @param isDisabled 是否停用
 * @return 停用時變淡的 modifier
 */
internal fun Modifier.disabledAppearance(isDisabled: Boolean): Modifier =
    if (isDisabled) alpha(LKOpacity.opacityDisabled).semantics { disabled() } else this

/**
 * 商品成本與三種運費
 *
 * @param form 欄位的內容
 * @param isEnabled 是否可以編輯
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun CostSection(
    form: OrderEditForm,
    isEnabled: Boolean,
    onIntent: (OrderEditIntent) -> Unit,
) {
    BLFormSection(title = stringResource(R.string.orders_edit_label_cost_nt)) {
        AmountRow(
            label = stringResource(R.string.orders_edit_label_item_cost),
            field = OrderEditAmountField.ITEM_COST,
            number = form.itemCost,
            isEnabled = isEnabled,
            onIntent = onIntent,
        )
        AmountRow(
            label = stringResource(R.string.orders_detail_label_foreign_local_shipping),
            field = OrderEditAmountField.FOREIGN_DOMESTIC_SHIPPING,
            number = form.foreignDomesticShipping,
            isEnabled = isEnabled,
            onIntent = onIntent,
        )
        AmountRow(
            label = stringResource(R.string.orders_detail_label_international_shipping),
            field = OrderEditAmountField.INTERNATIONAL_SHIPPING,
            number = form.internationalShipping,
            isEnabled = isEnabled,
            onIntent = onIntent,
        )
        AmountRow(
            label = stringResource(R.string.orders_detail_label_local_shipping),
            field = OrderEditAmountField.DOMESTIC_SHIPPING,
            number = form.domesticShipping,
            isEnabled = isEnabled,
            onIntent = onIntent,
        )
    }
}

/**
 * 一個新台幣金額，顯示到元
 *
 * @param label 欄位名稱
 * @param field 金額欄位
 * @param number 目前的內容
 * @param isEnabled 是否可以編輯
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun AmountRow(
    label: String,
    field: OrderEditAmountField,
    number: OrderEditNumber,
    isEnabled: Boolean,
    onIntent: (OrderEditIntent) -> Unit,
) {
    BLNumberRow(
        label = label,
        value = number.value,
        onValueChange = { onIntent(OrderEditIntent.AmountChanged(field, it)) },
        enabled = isEnabled,
    )
}

/**
 * 備註
 *
 * @param notes 目前的內容
 * @param isEnabled 是否可以編輯
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun NotesSection(
    notes: String,
    isEnabled: Boolean,
    onIntent: (OrderEditIntent) -> Unit,
) {
    BLFormSection(title = stringResource(R.string.orders_detail_label_notes)) {
        BLTextField(
            value = notes,
            onValueChange = { onIntent(OrderEditIntent.NotesChanged(it)) },
            label = stringResource(R.string.orders_edit_placeholder_enter_notes_optional),
            modifier = Modifier.formRowPadding(),
            minLines = MIN_NOTES_LINES,
            maxLines = MAX_NOTES_LINES,
            enabled = isEnabled,
        )
    }
}

/**
 * 原始訂單的單號；沒有單號時不顯示
 *
 * @param displayId 單號
 */
@Composable
internal fun OriginalOrderSection(displayId: String?) {
    if (displayId == null) return
    BLFormSection(title = stringResource(R.string.orders_edit_label_original_orders)) {
        BLValueRow(label = stringResource(R.string.orders_list_label_order_number), value = displayId)
    }
}

/** 收款狀態的名稱 */
internal val PaymentReceiptStatus.titleId: Int
    get() = when (this) {
        PaymentReceiptStatus.PENDING -> R.string.orders_filter_status_pending_payment
        PaymentReceiptStatus.RECEIVED -> R.string.orders_general_status_received
    }

/** 無卡付款而且折抵超過實付的預覽 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun OrderEditSectionsPreview() {
    val sample = sampleOrderEditEditor()
    val editor = sample.copy(
        flags = sample.flags.copy(
            hasRequiredFields = false,
            isCardless = true,
            isCardlessDeductionExceeded = true,
            showsReconciliationStatus = true,
        ),
    )
    LKTheme {
        Column(Modifier.padding(LKSpacing.spacing16)) {
            BasicSection(
                editor = editor,
                timeZone = ZoneOffset.UTC,
                nameFocus = remember { FocusRequester() },
                isEnabled = true,
                onIntent = {},
                onDateClick = {},
            )
            StatusSection(editor, isEnabled = true, onIntent = {})
            ReceivedAmountSection(editor, isEnabled = true, onIntent = {})
            CampaignSection(editor, isEnabled = false, onIntent = {})
        }
    }
}
