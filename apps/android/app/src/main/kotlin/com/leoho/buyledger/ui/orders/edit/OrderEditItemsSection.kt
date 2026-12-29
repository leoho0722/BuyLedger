package com.leoho.buyledger.ui.orders.edit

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
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.disabled
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditItem
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditNumber
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLNumberRow
import com.leoho.buyledger.ui.designsystem.BLTextField
import com.leoho.buyledger.ui.designsystem.BLValueRow
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.UNAVAILABLE_TEXT
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKStepper
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 商品名稱最多顯示的行數 */
private const val MAX_NAME_LINES = 3

/** 一項商品可以輸入的數量 */
private val quantityRange = 1..999

/**
 * 商品明細與新增商品的按鈕
 *
 * @param items 全部商品
 * @param currencyCode 單價使用的幣別代碼
 * @param isEnabled 是否可以編輯
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun OrderEditItemsSection(
    items: List<OrderEditItem>,
    currencyCode: String,
    isEnabled: Boolean,
    onIntent: (OrderEditIntent) -> Unit,
) {
    BLFormSection(
        title = stringResource(R.string.orders_edit_label_item_details_currency, currencyCode),
        footer = stringResource(
            if (items.isEmpty()) {
                R.string.orders_edit_message_there_items_yet
            } else {
                R.string.orders_edit_message_item_prices_recorded
            },
        ),
    ) {
        for (item in items) {
            key(item.id) { ItemFields(item, isEnabled, onIntent) }
        }
        AddRowButton(
            label = stringResource(R.string.orders_edit_label_add_item),
            isEnabled = isEnabled,
            onClick = { onIntent(OrderEditIntent.ItemAddRequested) },
        )
    }
}

/**
 * 一項商品的名稱、數量與單價
 *
 * @param item 要顯示的商品
 * @param isEnabled 是否可以編輯
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun ItemFields(
    item: OrderEditItem,
    isEnabled: Boolean,
    onIntent: (OrderEditIntent) -> Unit,
) {
    val unnamedItem = stringResource(R.string.orders_general_label_unnamed_item)
    Column(Modifier.fillMaxWidth().padding(vertical = LKSpacing.spacing4)) {
        Row(
            modifier = Modifier.padding(start = LKSpacing.spacing16, top = LKSpacing.spacing8),
            verticalAlignment = Alignment.Bottom,
        ) {
            BLTextField(
                value = item.name,
                onValueChange = { onIntent(OrderEditIntent.ItemNameChanged(item.id, it)) },
                label = stringResource(R.string.orders_list_label_item_name),
                modifier = Modifier.weight(1f),
                maxLines = MAX_NAME_LINES,
                enabled = isEnabled,
            )
            DeleteRowButton(item.name.ifBlank { unnamedItem }, isEnabled) {
                onIntent(OrderEditIntent.ItemsDeleted(listOf(item.id)))
            }
        }
        QuantityRow(item.quantity, isEnabled) { onIntent(OrderEditIntent.ItemQuantityChanged(item.id, it.toString())) }
        BLNumberRow(
            label = stringResource(R.string.orders_edit_label_unit_price),
            value = item.unitPrice.value,
            onValueChange = { onIntent(OrderEditIntent.ItemUnitPriceChanged(item.id, it)) },
            enabled = isEnabled,
        )
    }
}

/**
 * 數量；讀不懂時顯示「—」，不提供增減，否則會以錯誤的數量繼續計算
 *
 * @param quantity 目前的數量
 * @param isEnabled 是否可以編輯
 * @param onChange 使用者增減數量，參數是新的數量
 */
@Composable
private fun QuantityRow(
    quantity: OrderEditNumber,
    isEnabled: Boolean,
    onChange: (Int) -> Unit,
) {
    val count = quantity.value.toBigDecimalOrNull()?.toInt()
    if (count == null) {
        BLValueRow(label = stringResource(R.string.orders_edit_label_quantity), value = UNAVAILABLE_TEXT)
        return
    }
    val label = stringResource(R.string.orders_edit_label_quantity)

    /** 名稱，由加減鈕朗讀 */
    @Composable
    fun Label(labelModifier: Modifier) {
        Text(
            text = label,
            modifier = labelModifier.clearAndSetSemantics {},
            color = LKTheme.colors.textPrimary,
            style = LKTheme.typography.body,
        )
    }

    /** 加減鈕與目前的數量 */
    @Composable
    fun Control() {
        LKStepper(
            label = label,
            value = count,
            onValueChange = { if (isEnabled) onChange(it) },
            valueRange = quantityRange,
            // 元件的名稱寫在有按鈕的外框上，合併之後 TalkBack 才會停留並朗讀名稱與數量
            modifier = Modifier.semantics(mergeDescendants = true) { if (!isEnabled) disabled() },
            decreaseContentDescription = stringResource(R.string.orders_edit_quantity_decrease),
            increaseContentDescription = stringResource(R.string.orders_edit_quantity_increase),
        )
    }

    val rowModifier = Modifier
        .fillMaxWidth()
        .padding(horizontal = LKSpacing.spacing16, vertical = LKSpacing.spacing8)
        .disabledAppearance(isDisabled = !isEnabled)
    if (usesStackedLayout()) {
        Column(rowModifier, verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4)) {
            Label(Modifier)
            Control()
        }
    } else {
        Row(
            modifier = rowModifier,
            horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Label(Modifier.weight(1f))
            Control()
        }
    }
}

/** 有商品、數量讀不懂與沒有商品的預覽 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun OrderEditItemsSectionPreview() {
    val items = sampleOrderEditEditor().form.items
    LKTheme {
        Column(
            modifier = Modifier.padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
        ) {
            OrderEditItemsSection(items, currencyCode = "JPY", isEnabled = true, onIntent = {})
            OrderEditItemsSection(
                items = items.map { it.copy(quantity = OrderEditNumber(text = "", value = "")) },
                currencyCode = "JPY",
                isEnabled = false,
                onIntent = {},
            )
            OrderEditItemsSection(emptyList(), currencyCode = "TWD", isEnabled = true, onIntent = {})
        }
    }
}
