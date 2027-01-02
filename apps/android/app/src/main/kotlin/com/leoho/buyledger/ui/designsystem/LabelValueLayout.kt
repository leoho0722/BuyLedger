package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.FirstBaseline
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.PreviewLightDark
import androidx.compose.ui.unit.Constraints
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 名稱靠左、值靠右，第一行對齊基線；兩者放得下時都不換行
 *
 * [Modifier.weight] 只能固定比例，一邊很短時另一邊仍會提早換行，所以依文字的寬度分配
 *
 * @param label 名稱，只有一個元素
 * @param value 值，只有一個元素
 * @param modifier 套用在整組的 modifier，要決定寬度
 */
@Composable
internal fun LabelValueLayout(
    label: @Composable () -> Unit,
    value: @Composable () -> Unit,
    modifier: Modifier = Modifier,
) {
    Layout(contents = listOf(label, value), modifier = modifier) { (labels, values), constraints ->
        val available = (constraints.maxWidth - LKSpacing.spacing12.roundToPx()).coerceAtLeast(0)
        val labelWidth = labelWidth(
            available = available,
            label = labels.single().maxIntrinsicWidth(Constraints.Infinity),
            value = values.single().maxIntrinsicWidth(Constraints.Infinity),
        )
        val labelText = labels.single().measure(Constraints(maxWidth = labelWidth))
        val valueText = values.single().measure(Constraints(maxWidth = available - labelWidth))
        val baseline = maxOf(labelText[FirstBaseline], valueText[FirstBaseline])
        val labelTop = baseline - labelText[FirstBaseline]
        val valueTop = baseline - valueText[FirstBaseline]
        layout(constraints.maxWidth, maxOf(labelTop + labelText.height, valueTop + valueText.height)) {
            labelText.placeRelative(x = 0, y = labelTop)
            valueText.placeRelative(x = constraints.maxWidth - valueText.width, y = valueTop)
        }
    }
}

/**
 * 分給名稱的寬度，其餘給值；放不下時，不到一半的一邊保留原本的寬度，兩邊都超過時各佔一半
 *
 * @param available 名稱與值可以使用的寬度，不含間距
 * @param label 名稱不換行時的寬度
 * @param value 值不換行時的寬度
 * @return 名稱的寬度，不超過 [available]
 */
internal fun labelWidth(
    available: Int,
    label: Int,
    value: Int,
): Int {
    val half = available / 2
    return when {
        label + value <= available || value <= half -> available - value
        label <= half -> label
        else -> half
    }
}

/** 放得下、值太長、名稱太長與兩者都太長的預覽 */
@PreviewLightDark
@Composable
internal fun LabelValueLayoutPreview() {
    val rows = listOf(
        "截止時間" to "2026年12月24日 凌晨1:30",
        "備註" to "先聯絡客戶再出貨，款項已經收到，記得附上收據與保證書",
        "自訂的費用名稱非常長而且沒有辦法放在同一行裡面" to "NT$120",
        "自訂的費用名稱非常長而且沒有辦法放在同一行裡面" to "超過三十天的訂單與還沒有收款的訂單",
    )
    LKTheme {
        Column(
            modifier = Modifier.background(LKTheme.colors.bgSurface).padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16),
        ) {
            rows.forEach { (label, value) ->
                LabelValueLayout(
                    label = { Text(label, color = LKTheme.colors.textPrimary) },
                    value = { Text(value, color = LKTheme.colors.textSecondary, textAlign = TextAlign.End) },
                    modifier = Modifier.fillMaxWidth(),
                )
            }
        }
    }
}
