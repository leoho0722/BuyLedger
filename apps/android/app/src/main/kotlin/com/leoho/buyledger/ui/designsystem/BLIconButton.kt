package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.IconButtonDefaults
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.tooling.preview.PreviewLightDark
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.tokens.LKSize

/**
 * 只有圖示的按鈕，可以點擊的範圍至少 48dp
 *
 * @param icon 圖示
 * @param label 朗讀的名稱
 * @param onClick 使用者點了按鈕
 * @param modifier 套用在按鈕的 modifier
 * @param enabled 是否可以點擊
 * @param tint 圖示的顏色；沒有指定時使用主要的文字色
 */
@Composable
fun BLIconButton(
    icon: ImageVector,
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    tint: Color = LKTheme.colors.textPrimary,
) {
    IconButton(
        onClick = onClick,
        modifier = modifier,
        enabled = enabled,
        colors = IconButtonDefaults.iconButtonColors(
            contentColor = tint,
            disabledContentColor = LKTheme.colors.textDisabled,
        ),
    ) {
        Icon(icon, contentDescription = label, Modifier.size(LKSize.iconLg))
    }
}

/** 可以點擊與停用的預覽 */
@PreviewLightDark
@Composable
private fun BLIconButtonPreview() {
    LKTheme {
        Row {
            BLIconButton(LKIcons.Close, label = "關閉", onClick = {})
            BLIconButton(BLIcons.Trash, label = "刪除", onClick = {}, tint = LKTheme.colors.danger)
            BLIconButton(LKIcons.Plus, label = "新增", onClick = {}, enabled = false)
        }
    }
}
