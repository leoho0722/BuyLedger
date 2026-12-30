package com.leoho.buyledger.ui.orders.list

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import androidx.compose.ui.unit.Dp
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.presentation.orderlist.OrderListCategoryGroup
import com.leoho.buyledger.shared.presentation.orderlist.OrderListCategoryGroupKind
import com.leoho.buyledger.shared.presentation.orderlist.OrderListFilterSheet
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.ui.components.BLTestTags
import com.leoho.buyledger.ui.designsystem.BLExpandableRow
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLSearchField
import com.leoho.buyledger.ui.designsystem.BLSectionHeader
import com.leoho.buyledger.ui.designsystem.chart.scaledWithFont
import com.leoho.buyledger.ui.designsystem.formRowPadding
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.formatCount
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKBadge
import io.github.leoho0722.leokit.components.LKBadgeTone
import io.github.leoho0722.leokit.components.LKEmptyState
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 標準字級時一格的最小寬度 */
private val minCellWidth = LKSpacing.spacing64 + LKSpacing.spacing32

/**
 * 每一列放幾格類別；字級放大時只放一格
 *
 * @param availableWidth 一列可以使用的寬度
 * @return 至少是 1
 */
@Composable
internal fun categoryColumnCount(availableWidth: Dp): Int = if (usesStackedLayout()) {
    1
} else {
    fittingColumnCount(availableWidth, minCellWidth.scaledWithFont(), LKSpacing.spacing8)
}

/**
 * 計算一列放得下幾格
 *
 * @param availableWidth 一列可以使用的寬度
 * @param cellWidth 一格的最小寬度
 * @param spacing 相鄰兩格的距離
 * @return 放得下的格數；一格都放不下時仍是 1
 */
internal fun fittingColumnCount(
    availableWidth: Dp,
    cellWidth: Dp,
    spacing: Dp,
): Int = ((availableWidth + spacing) / (cellWidth + spacing)).toInt().coerceAtLeast(1)

/**
 * 篩選面板裡的類別：搜尋、「全部」，以及開團中與已收單的類別格
 *
 * @receiver 篩選面板的清單
 * @param sheet 篩選的草稿
 * @param columnCount 每一列的格數
 * @param itemModifier 決定每一項寬度與左右邊距的 modifier
 * @param onIntent 送出畫面的意圖
 */
internal fun LazyListScope.orderCategoryItems(
    sheet: OrderListFilterSheet,
    columnCount: Int,
    itemModifier: Modifier,
    onIntent: (OrderListIntent) -> Unit,
) {
    val selectedKeys = sheet.selectedCategories.mapTo(mutableSetOf(), ::nameKey)
    item(key = "categories", contentType = "categories") {
        Column(itemModifier) {
            BLSectionHeader(stringResource(R.string.orders_list_label_item_category))
            BLSearchField(
                query = sheet.searchText,
                onQueryChange = { onIntent(OrderListIntent.SheetSearchChanged(it)) },
                placeholder = stringResource(R.string.orders_filter_placeholder_search_categories),
                modifier = Modifier.padding(bottom = LKSpacing.spacing12),
            )
            BLFormSection {
                AllCategoriesRow(
                    isSelected = sheet.selectedCategories.isEmpty(),
                    onClick = { onIntent(OrderListIntent.SheetAllCategoriesTapped) },
                )
            }
        }
    }
    if (sheet.categoryGroups.isEmpty()) {
        item(key = "empty", contentType = "empty") {
            LKEmptyState(
                title = stringResource(R.string.orders_list_label_no_matching_categories),
                modifier = itemModifier,
                message = stringResource(R.string.orders_filter_message_try_another_search),
                icon = LKIcons.Search,
                compact = true,
            )
        }
    }
    sheet.categoryGroups.forEach { group ->
        item(key = "group/${group.kind}", contentType = "groupHeader") {
            CategoryGroupHeader(
                group = group,
                onToggle = { onIntent(OrderListIntent.SheetCategoryGroupToggled(group.kind)) },
                modifier = itemModifier,
            )
        }
        if (group.isExpanded) {
            itemsIndexed(
                items = group.visibleCategories.chunked(columnCount),
                key = { index, _ -> "row/${group.kind}/$index" },
                contentType = { _, _ -> "categoryRow" },
            ) { _, categories ->
                CategoryRow(
                    categories = categories,
                    selectedKeys = selectedKeys,
                    columnCount = columnCount,
                    onToggle = { onIntent(OrderListIntent.SheetCategoryToggled(it)) },
                    modifier = itemModifier.padding(bottom = LKSpacing.spacing8),
                )
            }
        }
    }
}

/**
 * 不限類別的一列，沒有選任何類別時是選取狀態
 *
 * @param isSelected 是否沒有選任何類別
 * @param onClick 使用者點了這一列
 */
@Composable
private fun AllCategoriesRow(isSelected: Boolean, onClick: () -> Unit) {
    val label = stringResource(R.string.common_action_label_all)
    Row(
        modifier = Modifier
            .testTag(BLTestTags.filterOption(label))
            .fillMaxWidth()
            .selectable(selected = isSelected, role = Role.RadioButton, onClick = onClick)
            .heightIn(min = LKSize.tapMinAndroid)
            .formRowPadding(),
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(BLIcons.Tag, contentDescription = null, Modifier.size(LKSize.iconMd), tint = LKTheme.colors.brand)
        Text(
            text = label,
            modifier = Modifier.weight(1f),
            color = LKTheme.colors.textPrimary,
            style = LKTheme.typography.body,
        )
        if (isSelected) SelectedMark()
    }
}

/**
 * 一組類別的標題，點擊展開或收合；展開的格子由清單另外建立，類別很多時也只建立看得到的
 *
 * @param group 一組類別
 * @param onToggle 使用者點了標題
 * @param modifier 套用在整列的 modifier
 */
@Composable
private fun CategoryGroupHeader(
    group: OrderListCategoryGroup,
    onToggle: () -> Unit,
    modifier: Modifier,
) {
    val name = stringResource(
        when (group.kind) {
            OrderListCategoryGroupKind.ONGOING -> R.string.common_general_label_active
            OrderListCategoryGroupKind.CLOSED -> R.string.common_general_label_closed
        },
    )
    val title = stringResource(R.string.orders_filter_label_group_header, name, formatCount(group.displayedCount))
    BLExpandableRow(
        isExpanded = group.isExpanded,
        onToggle = onToggle,
        modifier = modifier.padding(top = LKSpacing.spacing8),
        header = {
            if (usesStackedLayout()) {
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4)) {
                    CategoryGroupTexts(title, group.selectedCount)
                }
            } else {
                CategoryGroupTexts(title, group.selectedCount, Modifier.weight(1f))
            }
        },
        content = {},
    )
}

/**
 * 一組類別的名稱與已選的數量，由外層決定左右或上下排列
 *
 * @param title 名稱與類別的數量
 * @param selectedCount 已選的數量；0 時不顯示
 * @param titleModifier 套用在名稱的 modifier
 */
@Composable
private fun CategoryGroupTexts(
    title: String,
    selectedCount: Int,
    titleModifier: Modifier = Modifier,
) {
    Text(title, titleModifier, color = LKTheme.colors.textPrimary, style = LKTheme.typography.label)
    if (selectedCount > 0) {
        LKBadge(
            label = stringResource(R.string.orders_filter_label_selected_count, formatCount(selectedCount)),
            tone = LKBadgeTone.Brand,
        )
    }
}

/**
 * 一列類別格，同一列的高度相同
 *
 * @param categories 這一列的類別，最多 [columnCount] 個
 * @param selectedKeys 已選的類別，內容是 [nameKey] 的結果
 * @param columnCount 每一列的格數，不足時留白
 * @param onToggle 使用者勾選或取消一個類別
 * @param modifier 套用在整列的 modifier
 */
@Composable
private fun CategoryRow(
    categories: List<String>,
    selectedKeys: Set<String>,
    columnCount: Int,
    onToggle: (String) -> Unit,
    modifier: Modifier,
) {
    Row(
        modifier = modifier.height(IntrinsicSize.Min),
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
    ) {
        categories.forEach { category ->
            CategoryCell(
                category = category,
                isSelected = nameKey(category) in selectedKeys,
                onToggle = { onToggle(category) },
                modifier = Modifier.weight(1f).fillMaxHeight(),
            )
        }
        repeat(columnCount - categories.size) { Spacer(Modifier.weight(1f)) }
    }
}

/**
 * 一格類別，選取時有勾選圖示與主色框
 *
 * @param category 類別名稱，放不下時換行
 * @param isSelected 是否選取
 * @param onToggle 使用者勾選或取消
 * @param modifier 決定大小的 modifier
 */
@Composable
private fun CategoryCell(
    category: String,
    isSelected: Boolean,
    onToggle: () -> Unit,
    modifier: Modifier,
) {
    val colors = LKTheme.colors
    Row(
        modifier = modifier
            .testTag(BLTestTags.filterOption(category))
            .clip(LKShapes.md)
            .background(if (isSelected) colors.brandSubtle else colors.bgSubtle)
            .border(LKSize.hairline, if (isSelected) colors.brand else Color.Transparent, LKShapes.md)
            .toggleable(value = isSelected, role = Role.Checkbox, onValueChange = { onToggle() })
            .heightIn(min = LKSize.tapMinAndroid)
            .padding(LKSpacing.spacing8),
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (isSelected) SelectedMark()
        Text(category, color = colors.textPrimary, textAlign = TextAlign.Center, style = LKTheme.typography.body)
    }
}

/** 已選取的勾選圖示，選取的狀態由外層朗讀 */
@Composable
private fun SelectedMark() {
    Icon(LKIcons.Check, contentDescription = null, Modifier.size(LKSize.iconMd), tint = LKTheme.colors.brand)
}

/** 開團中展開、已收單收合的預覽 */
@PreviewLightDark
@Composable
internal fun OrderCategoryGridPreview() {
    LKTheme {
        LazyColumn(Modifier.background(LKTheme.colors.bgCanvas)) {
            orderCategoryItems(previewFilterSheet(), columnCount = 3, Modifier, onIntent = {})
        }
    }
}

/** 沒有符合的類別與兩倍字級的預覽 */
@Preview(fontScale = 2f)
@Composable
private fun OrderCategoryGridEmptyPreview() {
    LKTheme {
        LazyColumn(Modifier.background(LKTheme.colors.bgCanvas)) {
            orderCategoryItems(previewFilterSheet(emptyList()), columnCount = 1, Modifier, onIntent = {})
        }
    }
}
