package com.leoho.buyledger.ui.orders.edit

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditEditor
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditFee
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPicker
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLIconButton
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLNumberRow
import com.leoho.buyledger.ui.designsystem.BLPlainButton
import com.leoho.buyledger.ui.format.formatNumber
import com.leoho.buyledger.ui.format.formatPercentPoints
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 比例費用的單位 */
private const val RATE_UNIT = "%"

/** 固定金額的單位 */
private const val FIXED_UNIT = "TWD"

/** 比例費用固定顯示的小數位數 */
private val rateFractionDigits = 2..2

/** 固定金額的費用顯示的小數位數 */
private val fixedFractionDigits = 0..2

/** 輸入說明裡的百分比最多顯示的小數位數 */
private val noticeFractionDigits = 0..1

/** 輸入說明使用的範例比例，1.5 是 1.5% */
private const val NOTICE_EXAMPLE_RATE = "1.5"

/** 比例的下限 */
private const val MIN_RATE = "0"

/** 比例的上限 */
private const val MAX_RATE = "100"

/**
 * 由訂單來源與付款方式帶入的費用；沒有費用時不顯示
 *
 * @param editor 欄位的內容與狀態
 * @param isEnabled 是否可以編輯
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun SourceFeesSection(
    editor: OrderEditEditor,
    isEnabled: Boolean,
    onIntent: (OrderEditIntent) -> Unit,
) {
    val fees = editor.form.sourceFees
    if (fees.isEmpty()) return
    BLFormSection(
        title = stringResource(R.string.orders_edit_label_fees_section),
        footer = if (editor.flags.hasSourceFeeRate) rateInputNotice() else null,
    ) {
        FeeRows(fees, isEnabled, onIntent)
    }
}

/**
 * 其他費用與新增費用的按鈕
 *
 * @param editor 欄位的內容與狀態
 * @param isEnabled 是否可以編輯
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun OtherCostsSection(
    editor: OrderEditEditor,
    isEnabled: Boolean,
    onIntent: (OrderEditIntent) -> Unit,
) {
    BLFormSection(
        title = stringResource(R.string.orders_edit_label_other_costs_section),
        footer = if (editor.flags.hasOtherFeeRate) rateInputNotice() else null,
    ) {
        FeeRows(editor.form.otherFees, isEnabled, onIntent)
        AddRowButton(
            label = stringResource(R.string.orders_lookup_label_add_fee),
            isEnabled = isEnabled,
            onClick = { onIntent(OrderEditIntent.PickerOpened(OrderEditPicker.FEE_ITEM)) },
        )
    }
}

/**
 * 每筆費用一列：名稱、數值與刪除按鈕
 *
 * @param fees 要顯示的費用，名稱不重複
 * @param isEnabled 是否可以編輯
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun FeeRows(
    fees: List<OrderEditFee>,
    isEnabled: Boolean,
    onIntent: (OrderEditIntent) -> Unit,
) {
    for (fee in fees) {
        key(fee.name) {
            val isRate = fee.calculation == FeeCalculation.RATE
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                BLNumberRow(
                    label = fee.name,
                    value = fee.value.value,
                    onValueChange = { onIntent(OrderEditIntent.FeeValueChanged(fee.name, it)) },
                    modifier = Modifier.weight(1f),
                    fractionDigits = if (isRate) rateFractionDigits else fixedFractionDigits,
                    unit = if (isRate) RATE_UNIT else FIXED_UNIT,
                    enabled = isEnabled,
                )
                DeleteRowButton(fee.name, isEnabled) { onIntent(OrderEditIntent.FeeDeleted(fee.name)) }
            }
        }
    }
}

/**
 * 刪除一筆費用或商品的按鈕
 *
 * @param name 要刪除的項目，朗讀時使用
 * @param isEnabled 是否可以點擊
 * @param onClick 使用者點了刪除
 */
@Composable
internal fun DeleteRowButton(
    name: String,
    isEnabled: Boolean,
    onClick: () -> Unit,
) {
    BLIconButton(
        icon = BLIcons.Trash,
        label = stringResource(R.string.orders_edit_delete_row, name),
        onClick = onClick,
        enabled = isEnabled,
        tint = LKTheme.colors.dangerInk,
    )
}

/**
 * 卡片最後一列的新增按鈕
 *
 * @param label 要新增的項目
 * @param isEnabled 是否可以點擊
 * @param icon 文字前面的圖示
 * @param onClick 使用者點了新增
 */
@Composable
internal fun AddRowButton(
    label: String,
    isEnabled: Boolean,
    icon: ImageVector = LKIcons.Plus,
    onClick: () -> Unit,
) {
    BLPlainButton(
        label = label,
        onClick = onClick,
        icon = icon,
        enabled = isEnabled,
    )
}

/**
 * 組成輸入比例的說明
 *
 * @return 例如「輸入百分比例如 1.5 表示 1.5%；超出 0% ~ 100% 範圍會自動限制」
 */
@Composable
private fun rateInputNotice(): String = stringResource(
    R.string.orders_edit_message_fee_rate_input_notice,
    formatNumber(NOTICE_EXAMPLE_RATE, noticeFractionDigits),
    formatPercentPoints(NOTICE_EXAMPLE_RATE, noticeFractionDigits),
    formatPercentPoints(MIN_RATE, noticeFractionDigits),
    formatPercentPoints(MAX_RATE, noticeFractionDigits),
)

/** 比例與固定金額的預覽 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun OrderEditFeeSectionsPreview() {
    val editor = sampleOrderEditEditor()
    LKTheme {
        Column(Modifier.padding(LKSpacing.spacing16)) {
            SourceFeesSection(editor, isEnabled = true, onIntent = {})
            OtherCostsSection(editor, isEnabled = false, onIntent = {})
        }
    }
}
