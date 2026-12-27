package com.leoho.buyledger.ui.lookups

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceFeeRow
import com.leoho.buyledger.ui.designsystem.BLActionRow
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLIconButton
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLMenuRow
import com.leoho.buyledger.ui.designsystem.BLNumberField
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.joinNames
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 費用數值顯示的小數位數；比例與固定金額相同
 *
 * 主檔可能存有更多位數，沒有修改時不會改寫
 */
internal val feeValueFractionDigits: IntRange = 0..2

/**
 * 計算方式的單位；固定金額的單位由欄位下方的說明提供
 *
 * @receiver 費用的計算方式
 * @return 接在數值後面的單位；沒有時為 `null`
 */
internal fun FeeCalculation.valueUnit(): String? = when (this) {
    FeeCalculation.RATE -> "%"
    FeeCalculation.FIXED_AMOUNT -> null
}

/**
 * 一份費用清單的每一筆費用，最後是新增費用；放在 [BLFormSection] 裡
 *
 * 改選、移除與新增之前先清掉焦點，輸入中的文字才不會落到換過項目的欄位
 *
 * @param fees 依加入順序的費用，名稱不重複
 * @param canAddFee 是否還有可以加入的費用項目
 * @param isEnabled 是否可以編輯，儲存中不行
 * @param onAdd 使用者要新增一筆費用
 * @param onSelect 使用者改選費用項目，參數是原本與新的名稱
 * @param onValueChange 使用者改了數值，參數是費用項目的名稱與正規化的數值
 * @param onRemove 使用者移除一筆費用，參數是費用項目的名稱
 * @param paymentMethodName 這些費用所屬的付款方式，朗讀時用來分辨；訂單來源本身的費用為 `null`
 */
@Composable
internal fun OrderSourceFeeRows(
    fees: List<OrderSourceFeeRow>,
    canAddFee: Boolean,
    isEnabled: Boolean,
    onAdd: () -> Unit,
    onSelect: (previous: String, selected: String) -> Unit,
    onValueChange: (feeItemName: String, value: String) -> Unit,
    onRemove: (String) -> Unit,
    paymentMethodName: String? = null,
) {
    val focusManager = LocalFocusManager.current
    fees.forEach { fee ->
        val name = fee.feeItemName
        key(name) {
            Column(Modifier.fillMaxWidth()) {
                BLMenuRow(
                    label = stringResource(R.string.orders_lookup_label_fee_item),
                    options = fee.options,
                    selected = name,
                    displayName = { it },
                    onSelect = { selected ->
                        focusManager.clearFocus()
                        onSelect(name, selected)
                    },
                    enabled = isEnabled,
                )
                FeeValueRow(
                    fee = fee,
                    owner = joinNames(listOfNotNull(paymentMethodName, name)),
                    isEnabled = isEnabled,
                    onValueChange = { onValueChange(name, it) },
                    onRemove = {
                        focusManager.clearFocus()
                        onRemove(name)
                    },
                )
            }
        }
    }
    val addLabel = stringResource(R.string.orders_lookup_label_add_fee)
    BLActionRow(
        label = addLabel,
        icon = LKIcons.Plus,
        onClick = {
            focusManager.clearFocus()
            onAdd()
        },
        enabled = isEnabled && canAddFee,
        description = paymentMethodName?.let { joinNames(listOf(it, addLabel)) },
    )
}

/**
 * 一筆費用的數值與移除按鈕；大字級時名稱移到欄位上方
 *
 * @param fee 要顯示的費用
 * @param owner 費用項目的名稱，前面加上所屬的付款方式；朗讀時用來分辨同名的欄位
 * @param isEnabled 是否可以編輯
 * @param onValueChange 使用者改了數值，參數是正規化的數值
 * @param onRemove 使用者移除這筆費用
 */
@Composable
private fun FeeValueRow(
    fee: OrderSourceFeeRow,
    owner: String,
    isEnabled: Boolean,
    onValueChange: (String) -> Unit,
    onRemove: () -> Unit,
) {
    val label = stringResource(R.string.orders_lookup_label_fee_value)
    val isStacked = usesStackedLayout()
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(start = LKSpacing.spacing16, end = LKSpacing.spacing4, bottom = LKSpacing.spacing8),
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
    ) {
        if (isStacked) FeeValueLabel(label, Modifier)
        Row(
            horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            if (!isStacked) FeeValueLabel(label, Modifier.weight(1f))
            BLNumberField(
                value = fee.value,
                onValueChange = onValueChange,
                label = joinNames(listOf(owner, label)),
                modifier = Modifier.weight(1f),
                fractionDigits = feeValueFractionDigits,
                unit = fee.calculation.valueUnit(),
                enabled = isEnabled,
                textStyle = LKTheme.typography.body,
            )
            BLIconButton(
                icon = BLIcons.MinusCircle,
                label = joinNames(listOf(owner, stringResource(R.string.common_action_button_delete))),
                onClick = onRemove,
                enabled = isEnabled,
                tint = LKTheme.colors.danger,
            )
        }
    }
}

/**
 * 費用數值的名稱，由欄位朗讀
 *
 * @param text 名稱
 * @param modifier 套用在名稱的 modifier
 */
@Composable
private fun FeeValueLabel(text: String, modifier: Modifier) {
    Text(
        text = text,
        modifier = modifier.clearAndSetSemantics {},
        color = LKTheme.colors.textPrimary,
        style = LKTheme.typography.body,
    )
}

/** 兩筆費用與新增的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun OrderSourceFeeRowsPreview() {
    LKTheme {
        Column(Modifier.background(LKTheme.colors.bgCanvas).padding(LKSpacing.spacing16)) {
            BLFormSection(title = "訂單來源的費用") {
                OrderSourceFeeRows(
                    fees = listOf(
                        OrderSourceFeeRow("平台手續費", FeeCalculation.RATE, value = "5", options = emptyList()),
                        OrderSourceFeeRow("包材費", FeeCalculation.FIXED_AMOUNT, value = "30", options = emptyList()),
                    ),
                    canAddFee = true,
                    isEnabled = true,
                    onAdd = {},
                    onSelect = { _, _ -> },
                    onValueChange = { _, _ -> },
                    onRemove = {},
                )
            }
        }
    }
}
