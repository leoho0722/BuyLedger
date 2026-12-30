package com.leoho.buyledger.ui.lookups

import androidx.annotation.StringRes
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.presentation.lookups.feeitems.FeeItemForm
import com.leoho.buyledger.shared.presentation.lookups.feeitems.FeeItemFormRejection
import com.leoho.buyledger.shared.presentation.lookups.feeitems.FeeItemManagementForm
import com.leoho.buyledger.shared.presentation.lookups.feeitems.FeeItemManagementIntent
import com.leoho.buyledger.ui.designsystem.BLConfirmDialog
import com.leoho.buyledger.ui.designsystem.BLDialogAction
import com.leoho.buyledger.ui.designsystem.BLFormProblem
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLMenuRow
import com.leoho.buyledger.ui.designsystem.BLNumberRow
import com.leoho.buyledger.ui.designsystem.BLToggleRow
import com.leoho.buyledger.ui.format.formatPercent
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 比例的下限，0% */
private const val LOWEST_RATE = "0"

/** 比例的上限，100% */
private const val HIGHEST_RATE = "1"

/**
 * 新增或編輯費用項目的表單，以及同名時選擇保留哪一份設定的確認
 *
 * @param form 表單的內容；沒有時為 `null`
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun FeeItemFormSheet(form: FeeItemManagementForm?, onIntent: (FeeItemManagementIntent) -> Unit) {
    val addTitle = stringResource(LookupListKind.FEE_ITEM.addFormTitleId)
    val addLabel = stringResource(R.string.orders_list_button_add)
    val editTitle = stringResource(LookupListKind.FEE_ITEM.editFormTitleId)
    val saveLabel = stringResource(R.string.orders_edit_button_save)
    LookupFormSheet(
        form = form,
        frameOf = { shownForm ->
            when (shownForm) {
                is FeeItemManagementForm.Add -> shownForm.form.toFrame(addTitle, addLabel)
                is FeeItemManagementForm.Edit -> shownForm.form.toFrame(editTitle, saveLabel)
            }
        },
        actions = LookupFormActions(
            onSubmit = { onIntent(FeeItemManagementIntent.SaveTapped) },
            onCancel = { onIntent(FeeItemManagementIntent.CancelTapped) },
            onDiscardConfirm = { onIntent(FeeItemManagementIntent.DiscardConfirmed) },
            onDiscardCancel = { onIntent(FeeItemManagementIntent.DiscardCancelled) },
        ),
    ) { shownForm ->
        when (shownForm) {
            is FeeItemManagementForm.Add ->
                FeeItemFormContent(shownForm.form, R.string.orders_lookup_message_item_addition_failed, onIntent)

            is FeeItemManagementForm.Edit ->
                FeeItemFormContent(shownForm.form, R.string.orders_lookup_message_fee_item_update_failed, onIntent)
        }
    }
    if (form is FeeItemManagementForm.Edit && form.form.isMergeConfirmationPresented) FeeItemMergeDialog(onIntent)
}

/**
 * 換成表單外框需要的內容
 *
 * @receiver 新增或編輯的表單
 * @param title 標題
 * @param submitLabel 送出按鈕的名稱
 * @return 表單的外框
 */
private fun FeeItemForm.toFrame(title: String, submitLabel: String): LookupFormFrame = LookupFormFrame(
    title = title,
    submitLabel = submitLabel,
    canSubmit = canSubmit,
    isSaving = isSaving,
    hasUnsavedChanges = hasUnsavedChanges,
    isDiscardConfirmationPresented = isDiscardConfirmationPresented,
)

/**
 * 費用項目的欄位與沒有存成功的原因
 *
 * @param form 表單的內容
 * @param saveFailedId 儲存失敗的說明
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun FeeItemFormContent(
    form: FeeItemForm,
    @StringRes saveFailedId: Int,
    onIntent: (FeeItemManagementIntent) -> Unit,
) {
    FeeItemFields(
        name = form.name,
        calculation = form.calculation,
        rateBase = form.rateBase.takeIf { form.showsRateBase },
        rounding = form.rounding,
        value = form.value,
        appliesToNewOrders = form.appliesToNewOrders,
        isEnabled = !form.isSaving,
        onIntent = onIntent,
    )
    BLFormProblem(form.rejection?.let { feeItemRejectionText(it) })
    LookupProblemMessage(
        problem = form.problem,
        saveFailedId = saveFailedId,
        onReload = { onIntent(FeeItemManagementIntent.LoadLatestTapped) },
    )
}

/**
 * 費用項目的全部欄位
 *
 * @param name 目前輸入的名稱
 * @param calculation 計算方式
 * @param rateBase 比例的計算基準；不適用時為 `null`，不顯示
 * @param rounding 尾數處理
 * @param value 正規化的預設值：比例是百分比，固定金額是新台幣金額
 * @param appliesToNewOrders 新訂單是否自動帶入
 * @param isEnabled 是否可以編輯，儲存中不行
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun FeeItemFields(
    name: String,
    calculation: FeeCalculation,
    rateBase: FeeRateBase?,
    rounding: FeeRounding,
    value: String,
    appliesToNewOrders: Boolean,
    isEnabled: Boolean,
    onIntent: (FeeItemManagementIntent) -> Unit,
) {
    LookupNameSection(
        label = stringResource(LookupListKind.FEE_ITEM.nameFieldId),
        name = name,
        isEnabled = isEnabled,
        onNameChange = { onIntent(FeeItemManagementIntent.NameChanged(it)) },
    )
    BLFormSection {
        ChoiceRow(
            label = stringResource(R.string.orders_lookup_label_fee_item_calculation),
            options = FeeCalculation.entries,
            selected = calculation,
            titleIdOf = { it.titleId },
            onSelect = { onIntent(FeeItemManagementIntent.CalculationSelected(it)) },
            isEnabled = isEnabled,
        )
        if (rateBase != null) {
            ChoiceRow(
                label = stringResource(R.string.orders_lookup_label_fee_item_rate_base),
                options = FeeRateBase.entries,
                selected = rateBase,
                titleIdOf = { it.titleId },
                onSelect = { onIntent(FeeItemManagementIntent.RateBaseSelected(it)) },
                isEnabled = isEnabled,
            )
        }
        ChoiceRow(
            label = stringResource(R.string.orders_lookup_label_fee_item_rounding),
            options = FeeRounding.entries,
            selected = rounding,
            titleIdOf = { it.titleId },
            onSelect = { onIntent(FeeItemManagementIntent.RoundingSelected(it)) },
            isEnabled = isEnabled,
        )
    }
    BLFormSection(footer = stringResource(R.string.orders_lookup_message_fee_item_value_hint)) {
        BLNumberRow(
            label = stringResource(R.string.orders_lookup_label_fee_item_default_value),
            value = value,
            onValueChange = { onIntent(FeeItemManagementIntent.ValueChanged(it)) },
            fractionDigits = feeValueFractionDigits,
            unit = calculation.valueUnit(),
            enabled = isEnabled,
        )
    }
    BLFormSection {
        BLToggleRow(
            label = stringResource(R.string.orders_lookup_label_fee_item_applies_to_new_orders),
            isOn = appliesToNewOrders,
            onChange = { onIntent(FeeItemManagementIntent.AppliesToNewOrdersChanged(it)) },
            enabled = isEnabled,
        )
    }
}

/**
 * 從固定的選項選一個，選項的名稱是字串資源
 *
 * @param T 選項的型別
 * @param label 名稱
 * @param options 全部選項
 * @param selected 目前的選擇
 * @param titleIdOf 選項名稱的字串資源
 * @param onSelect 使用者選了另一個選項
 * @param isEnabled 是否可以點選
 */
@Composable
private fun <T> ChoiceRow(
    label: String,
    options: List<T>,
    selected: T,
    titleIdOf: (T) -> Int,
    onSelect: (T) -> Unit,
    isEnabled: Boolean,
) {
    val titles = options.associateWith { stringResource(titleIdOf(it)) }
    BLMenuRow(
        label = label,
        options = options,
        selected = selected,
        displayName = { titles.getValue(it) },
        onSelect = onSelect,
        enabled = isEnabled,
    )
}

/** 計算方式的名稱 */
@get:StringRes
private val FeeCalculation.titleId: Int
    get() = when (this) {
        FeeCalculation.FIXED_AMOUNT -> R.string.orders_lookup_label_calculation_fixed_amount
        FeeCalculation.RATE -> R.string.orders_lookup_label_calculation_rate
    }

/** 比例基準的名稱 */
@get:StringRes
private val FeeRateBase.titleId: Int
    get() = when (this) {
        FeeRateBase.FOREIGN_CARD_PAYMENT -> R.string.orders_lookup_label_rate_base_foreign_card_payment
        FeeRateBase.CHARGED_AMOUNT -> R.string.orders_lookup_label_rate_base_charged_amount
    }

/** 尾數處理的名稱 */
@get:StringRes
private val FeeRounding.titleId: Int
    get() = when (this) {
        FeeRounding.UNROUNDED -> R.string.orders_lookup_label_rounding_unrounded
        FeeRounding.ROUND_UP -> R.string.orders_lookup_label_rounding_up
        FeeRounding.ROUND_HALF_UP -> R.string.orders_lookup_label_rounding_half_up
        FeeRounding.ROUND_DOWN -> R.string.orders_lookup_label_rounding_down
    }

/**
 * 業務規則不接受的原因
 *
 * @param rejection 不接受的原因
 * @return 說明哪一個欄位不符合規則；計算方式被引用時每行列出一個訂單來源
 */
@Composable
private fun feeItemRejectionText(rejection: FeeItemFormRejection): String = when (rejection) {
    FeeItemFormRejection.EmptyName -> stringResource(R.string.orders_lookup_message_fee_item_name_required)

    FeeItemFormRejection.RateOutOfRange -> stringResource(
        R.string.orders_lookup_message_fee_item_rate_range,
        formatPercent(LOWEST_RATE, fractionDigits = 0..0),
        formatPercent(HIGHEST_RATE, fractionDigits = 0..0),
    )

    FeeItemFormRejection.NegativeFixedAmount ->
        stringResource(R.string.orders_lookup_message_fee_item_amount_negative)

    FeeItemFormRejection.NameAlreadyUsed -> stringResource(R.string.orders_lookup_message_fee_item_name_exists)

    is FeeItemFormRejection.CalculationLocked -> stringResource(
        R.string.orders_lookup_message_fee_item_calculation_locked,
        rejection.referencingOrderSources.joinToString("\n"),
    )
}

/**
 * 已經有同名的費用項目時，選擇合併後保留哪一份設定；疊在仍開著的表單上
 *
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun FeeItemMergeDialog(onIntent: (FeeItemManagementIntent) -> Unit) {
    BLConfirmDialog(
        title = stringResource(R.string.orders_lookup_label_fee_item_merge_title),
        message = stringResource(R.string.orders_lookup_message_fee_item_merge_notice),
        actions = listOf(
            BLDialogAction(
                label = stringResource(R.string.orders_lookup_label_merge_keep_existing),
                onClick = { onIntent(FeeItemManagementIntent.MergeKeepingExistingConfirmed) },
            ),
            BLDialogAction(
                label = stringResource(R.string.orders_lookup_label_merge_use_edited),
                onClick = { onIntent(FeeItemManagementIntent.MergeUsingEditedConfirmed) },
            ),
        ),
        cancelLabel = stringResource(R.string.common_action_cancel),
        onCancel = { onIntent(FeeItemManagementIntent.MergeCancelled) },
    )
}

/** 比例的費用項目超出範圍的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun FeeItemFieldsPreview() {
    LKTheme {
        Column(
            modifier = Modifier.background(LKTheme.colors.bgCanvas).padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
        ) {
            FeeItemFields(
                name = "刷卡手續費",
                calculation = FeeCalculation.RATE,
                rateBase = FeeRateBase.FOREIGN_CARD_PAYMENT,
                rounding = FeeRounding.ROUND_HALF_UP,
                value = "150",
                appliesToNewOrders = true,
                isEnabled = true,
                onIntent = {},
            )
            BLFormProblem(feeItemRejectionText(FeeItemFormRejection.RateOutOfRange))
        }
    }
}

/** 同名合併確認的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun FeeItemMergeDialogPreview() {
    LKTheme { FeeItemMergeDialog(onIntent = {}) }
}
