package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.ui.overlay.TrackPresentation
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKMenu
import io.github.leoho0722.leokit.components.LKMenuItem

/**
 * 從所在位置展開的選單，外觀使用 LeoKit 的 [LKMenu]；展開期間登記 [TrackPresentation]
 *
 * 選了任何一項都先收起再執行，項目的 `onSelect` 不必自己收起選單
 *
 * @param isExpanded 是否展開
 * @param items 選單的項目
 * @param onClose 要收起選單：選了一項、點外側或按返回鍵
 */
@Composable
fun BLMenu(
    isExpanded: Boolean,
    items: List<LKMenuItem>,
    onClose: () -> Unit,
) {
    TrackPresentation(isPresented = isExpanded)
    LKMenu(
        expanded = isExpanded,
        onDismissRequest = onClose,
        items = items.map { item ->
            if (item is LKMenuItem.Action) {
                item.copy(
                    onSelect = {
                        onClose()
                        item.onSelect()
                    },
                )
            } else {
                item
            }
        },
    )
}

/** 有分組、勾選與危險動作的預覽 */
@PreviewLightDark
@Composable
private fun BLMenuPreview() {
    LKTheme {
        Box(Modifier.background(LKTheme.colors.bgCanvas).fillMaxSize()) {
            BLMenu(
                isExpanded = true,
                items = listOf(
                    LKMenuItem.Action("編輯開團", onSelect = {}, icon = BLIcons.Pencil),
                    LKMenuItem.Group("狀態"),
                    LKMenuItem.Action("進行中", onSelect = {}, isChecked = true),
                    LKMenuItem.Separator,
                    LKMenuItem.Action("刪除開團", onSelect = {}, icon = BLIcons.Trash, isDanger = true),
                ),
                onClose = {},
            )
        }
    }
}
