package com.leoho.buyledger.ui.fx

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.selection.selectable
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.formatNumber
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 可以直接選擇的金額，單位是來源幣別 */
private val quickAmounts = listOf("10000", "50000", "100000", "500000")

/**
 * 一排常用的金額，和目前金額相同的顯示成選取；字級放大時由上而下排列
 *
 * @param amount 目前的金額
 * @param onSelect 使用者選了一個金額
 */
@Composable
internal fun FxQuickAmounts(amount: String, onSelect: (String) -> Unit) {
    val spacing = Arrangement.spacedBy(LKSpacing.spacing8)
    if (usesStackedLayout()) {
        Column(verticalArrangement = spacing) {
            quickAmounts.forEach { QuickAmountButton(it, isSameAmount(it, amount), onSelect, Modifier.fillMaxWidth()) }
        }
    } else {
        Row(horizontalArrangement = spacing) {
            quickAmounts.forEach { QuickAmountButton(it, isSameAmount(it, amount), onSelect, Modifier.weight(1f)) }
        }
    }
}

/**
 * 一個常用的金額
 *
 * @param amount 金額
 * @param isSelected 是不是目前的金額
 * @param onSelect 使用者選了這個金額
 * @param modifier 決定寬度的 modifier
 */
@Composable
private fun QuickAmountButton(
    amount: String,
    isSelected: Boolean,
    onSelect: (String) -> Unit,
    modifier: Modifier,
) {
    val colors = LKTheme.colors
    Text(
        text = formatNumber(amount, fractionDigits = 0..0),
        modifier = modifier
            .clip(LKShapes.md)
            .background(if (isSelected) colors.brandSubtle else colors.bgSurface)
            .border(LKSize.hairline, if (isSelected) colors.brand else colors.borderControl, LKShapes.md)
            .selectable(selected = isSelected, role = Role.Button) { onSelect(amount) }
            .defaultMinSize(minHeight = LKSize.tapMinAndroid)
            .wrapContentHeight()
            .padding(LKSpacing.spacing8),
        color = if (isSelected) colors.brandInk else colors.textPrimary,
        textAlign = TextAlign.Center,
        style = LKTheme.typography.footnote.copy(fontWeight = FontWeight.SemiBold),
    )
}

/**
 * 兩個金額是不是相等，不比較小數位數，所以 `10000` 和 `10000.00` 相等
 *
 * @param first 正規化的十進位字串
 * @param second 另一個正規化的十進位字串
 * @return 數值相等時為 `true`；其中一個讀不懂時為 `false`
 */
internal fun isSameAmount(first: String, second: String): Boolean {
    val firstValue = first.toBigDecimalOrNull() ?: return false
    val secondValue = second.toBigDecimalOrNull() ?: return false
    return firstValue.compareTo(secondValue) == 0
}
