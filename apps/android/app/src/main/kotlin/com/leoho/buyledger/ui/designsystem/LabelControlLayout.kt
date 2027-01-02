package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.tooling.preview.PreviewLightDark
import androidx.compose.ui.unit.Constraints
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKSegmentedControl
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 名稱在左、控制項占滿右側；控制項的文字在右側會換行，或字級放大時，控制項改放到名稱下方
 *
 * @param label 名稱，只有一個元素
 * @param control 寬度可以變動的控制項，只有一個元素
 * @param modifier 套用在整組的 modifier，要決定寬度
 */
@Composable
internal fun LabelControlLayout(
    label: @Composable () -> Unit,
    control: @Composable () -> Unit,
    modifier: Modifier = Modifier,
) {
    val isAlwaysStacked = usesStackedLayout()
    Layout(contents = listOf(label, control), modifier = modifier) { (labels, controls), constraints ->
        val width = constraints.maxWidth
        val labelItem = labels.single().measure(Constraints(maxWidth = width))
        val sideWidth = width - labelItem.width - LKSpacing.spacing12.roundToPx()
        val isStacked = isAlwaysStacked || sideWidth <= 0 ||
            controls.single().minIntrinsicHeight(sideWidth) > controls.single().minIntrinsicHeight(width)
        if (isStacked) {
            val controlItem = controls.single().measure(Constraints(maxWidth = width))
            val controlTop = labelItem.height + LKSpacing.spacing8.roundToPx()
            layout(width, controlTop + controlItem.height) {
                labelItem.placeRelative(x = 0, y = 0)
                controlItem.placeRelative(x = 0, y = controlTop)
            }
        } else {
            val controlItem = controls.single().measure(Constraints(maxWidth = sideWidth))
            val height = maxOf(labelItem.height, controlItem.height)
            layout(width, height) {
                labelItem.placeRelative(x = 0, y = (height - labelItem.height) / 2)
                controlItem.placeRelative(x = width - controlItem.width, y = (height - controlItem.height) / 2)
            }
        }
    }
}

/** 放得下與會換行的預覽 */
@PreviewLightDark
@Composable
internal fun LabelControlLayoutPreview() {
    LKTheme {
        Column(
            modifier = Modifier.background(LKTheme.colors.bgSurface).padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16),
        ) {
            listOf(
                "收款狀態" to listOf("待收款", "已收款"),
                "Payment Status" to listOf("Pending Payment", "Received"),
            ).forEach { (label, options) ->
                LabelControlLayout(
                    label = { Text(label, color = LKTheme.colors.textPrimary, style = LKTheme.typography.body) },
                    control = { LKSegmentedControl(options, selectedIndex = 0, onSelect = {}, fullWidth = true) },
                    modifier = Modifier.fillMaxWidth(),
                )
            }
        }
    }
}
