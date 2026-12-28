package com.leoho.buyledger.ui.lookups

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.designsystem.BLIconButton
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLMenu
import com.leoho.buyledger.ui.designsystem.BLRowDivider
import com.leoho.buyledger.ui.designsystem.cardRow
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatConjunction
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKBadge
import io.github.leoho0722.leokit.components.LKMenuItem
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 主檔清單的一列要顯示的內容
 *
 * @property name 名稱，也是修改與刪除的對象
 * @property badges 名稱後面的分類
 * @property subtitle 名稱下方的補充；沒有時為 `null`
 */
internal data class LookupRowItem(
    val name: String,
    val badges: List<String> = emptyList(),
    val subtitle: String? = null,
)

/**
 * 主檔清單的一列：名稱、分類與補充，最後面是修改與刪除的選單
 *
 * 點擊列本身沒有動作；朗讀時整列是一個元素，修改與刪除也能直接從列執行，不必先找到選單的按鈕
 *
 * @param item 要顯示的內容
 * @param editLabel 修改動作的名稱
 * @param onEdit 使用者選了修改
 * @param onDelete 使用者選了刪除
 * @param modifier 外部傳入的 modifier
 */
@Composable
internal fun LookupRow(
    item: LookupRowItem,
    editLabel: String,
    onEdit: () -> Unit,
    onDelete: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val deleteLabel = stringResource(R.string.common_action_button_delete)
    val description = item.subtitle ?: formatConjunction(item.badges, currentLocale)
    Row(
        modifier = modifier.fillMaxWidth().padding(start = LKSpacing.spacing16),
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        LookupRowSummary(
            item = item,
            modifier = Modifier
                .weight(1f)
                .semantics(mergeDescendants = true) {
                    if (description.isNotEmpty()) stateDescription = description
                    customActions = listOf(
                        CustomAccessibilityAction(editLabel) {
                            onEdit()
                            true
                        },
                        CustomAccessibilityAction(deleteLabel) {
                            onDelete()
                            true
                        },
                    )
                },
        )
        LookupRowMenu(item.name, editLabel, deleteLabel, onEdit, onDelete)
    }
}

/**
 * 名稱、分類與補充；大字級時分類移到名稱下方。分類與補充由列的狀態朗讀
 *
 * @param item 要顯示的內容
 * @param modifier 套用在整個摘要的 modifier
 */
@Composable
private fun LookupRowSummary(item: LookupRowItem, modifier: Modifier) {
    val isStacked = usesStackedLayout()
    Row(
        modifier = modifier
            .defaultMinSize(minHeight = LKSize.tapMinAndroid)
            .padding(vertical = LKSpacing.spacing12),
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4)) {
            Text(item.name, color = LKTheme.colors.textPrimary, style = LKTheme.typography.body)
            if (item.subtitle != null) {
                Text(
                    text = item.subtitle,
                    modifier = Modifier.clearAndSetSemantics {},
                    color = LKTheme.colors.textSecondary,
                    style = LKTheme.typography.footnote,
                )
            }
            if (isStacked) LookupRowBadges(item.badges)
        }
        if (!isStacked) LookupRowBadges(item.badges)
    }
}

/**
 * 名稱的分類，不朗讀
 *
 * @param badges 分類的名稱；沒有時不佔空間
 */
@Composable
private fun LookupRowBadges(badges: List<String>) {
    if (badges.isEmpty()) return
    FlowRow(
        modifier = Modifier.clearAndSetSemantics {},
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
    ) {
        badges.forEach { LKBadge(it) }
    }
}

/**
 * 修改與刪除的選單，以及開啟它的按鈕
 *
 * @param name 這一列的名稱，按鈕會朗讀
 * @param editLabel 修改動作的名稱
 * @param deleteLabel 刪除動作的名稱
 * @param onEdit 使用者選了修改
 * @param onDelete 使用者選了刪除
 */
@Composable
private fun LookupRowMenu(
    name: String,
    editLabel: String,
    deleteLabel: String,
    onEdit: () -> Unit,
    onDelete: () -> Unit,
) {
    var isExpanded by remember { mutableStateOf(false) }
    Box {
        BLIconButton(
            icon = BLIcons.MoreVert,
            label = stringResource(R.string.lookups_row_actions, name),
            onClick = { isExpanded = true },
            tint = LKTheme.colors.textSecondary,
        )
        BLMenu(
            isExpanded = isExpanded,
            items = listOf(
                LKMenuItem.Action(label = editLabel, onSelect = onEdit, icon = BLIcons.Pencil),
                LKMenuItem.Action(label = deleteLabel, onSelect = onDelete, icon = BLIcons.Trash, isDanger = true),
            ),
            onClose = { isExpanded = false },
        )
    }
}

/** 只有名稱、有分類與有補充的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun LookupRowPreview() {
    val items = listOf(
        LookupRowItem("美妝"),
        LookupRowItem("無卡分期 (需要先確認額度的付款方式)", badges = listOf("無卡", "銀行匯款")),
        LookupRowItem("刷卡手續費", subtitle = "比例 1.5%"),
    )
    LKTheme {
        Column(Modifier.background(LKTheme.colors.bgCanvas).padding(LKSpacing.spacing16)) {
            items.forEachIndexed { index, item ->
                Column(Modifier.cardRow(index, items.lastIndex)) {
                    LookupRow(item, editLabel = "編輯", onEdit = {}, onDelete = {})
                    if (index < items.lastIndex) BLRowDivider(startIndent = LKSpacing.spacing16)
                }
            }
        }
    }
}
