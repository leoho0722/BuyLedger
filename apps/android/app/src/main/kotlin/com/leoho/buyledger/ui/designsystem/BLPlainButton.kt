package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.size
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.tooling.preview.PreviewLightDark
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.tokens.LKOpacity
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 只有文字、沒有底色的按鈕，外觀和 LeoKit 的 `LKButtonVariant.Plain` 相同
 *
 * LeoKit 0.3.0 停用時會在文字後面畫半透明的黑底，修正之前由這個元件代替
 *
 * @param label 按鈕的文字
 * @param onClick 使用者點了按鈕
 * @param modifier 套用在按鈕的 modifier
 * @param icon 文字前面的圖示，只是裝飾；沒有時為 `null`
 * @param enabled 是否可以點擊
 */
@Composable
fun BLPlainButton(
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    icon: ImageVector? = null,
    enabled: Boolean = true,
) {
    val color = LKTheme.colors.brand
    TextButton(
        onClick = onClick,
        modifier = modifier.defaultMinSize(minHeight = LKSize.controlHMd),
        enabled = enabled,
        shape = LKShapes.md,
        colors = ButtonDefaults.textButtonColors(
            contentColor = color,
            disabledContentColor = color.copy(alpha = LKOpacity.opacityDisabled),
        ),
        contentPadding = PaddingValues(horizontal = LKSpacing.spacing8),
    ) {
        Row(
            horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            if (icon != null) Icon(icon, contentDescription = null, Modifier.size(LKSize.iconMd))
            Text(label, style = LKTheme.typography.label)
        }
    }
}

/** 可以點擊、停用與有圖示的預覽 */
@PreviewLightDark
@Composable
internal fun BLPlainButtonPreview() {
    LKTheme {
        Column(Modifier.background(LKTheme.colors.bgCanvas)) {
            BLPlainButton(label = "儲存", onClick = {})
            BLPlainButton(label = "儲存", onClick = {}, enabled = false)
            BLPlainButton(label = "新增費用", onClick = {}, icon = LKIcons.Plus)
        }
    }
}
