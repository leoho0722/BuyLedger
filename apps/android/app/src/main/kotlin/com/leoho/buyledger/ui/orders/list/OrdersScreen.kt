package com.leoho.buyledger.ui.orders.list

import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.minus
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.presentation.orderlist.OrderListDatePeriod
import com.leoho.buyledger.shared.presentation.orderlist.OrderListFilterOptions
import com.leoho.buyledger.shared.presentation.orderlist.OrderListFilterSheet
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.orderlist.OrderListLoadState
import com.leoho.buyledger.shared.presentation.orderlist.OrderListRow
import com.leoho.buyledger.shared.presentation.orderlist.OrderListSection
import com.leoho.buyledger.shared.presentation.orderlist.OrderListSectionKind
import com.leoho.buyledger.shared.presentation.orderlist.OrderListState
import com.leoho.buyledger.ui.components.BLOrderRow
import com.leoho.buyledger.ui.components.BLTestTags
import com.leoho.buyledger.ui.components.OrderRowTrailing
import com.leoho.buyledger.ui.components.orderRowDividerInset
import com.leoho.buyledger.ui.components.titleId
import com.leoho.buyledger.ui.designsystem.BLIconButton
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLMenu
import com.leoho.buyledger.ui.designsystem.BLPlainButton
import com.leoho.buyledger.ui.designsystem.BLRowDivider
import com.leoho.buyledger.ui.designsystem.BLScreen
import com.leoho.buyledger.ui.designsystem.cardRow
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatCount
import com.leoho.buyledger.ui.format.formatDate
import com.leoho.buyledger.ui.format.formatRevenueAndProfit
import com.leoho.buyledger.ui.format.zoneIdOrNull
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKButton
import io.github.leoho0722.leokit.components.LKButtonVariant
import io.github.leoho0722.leokit.components.LKEmptyState
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.components.LKMenuItem
import io.github.leoho0722.leokit.components.LKSpinner
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId
import java.time.ZoneOffset

/** 多選時訂單列往右移，留給勾選圖示的寬度 */
private val selectionInset = LKSpacing.spacing16 + LKSize.iconLg

/** 清單內容的寬度，寬的畫面不會拉得太長 */
private val columnModifier: Modifier = Modifier.widthIn(max = LKSize.contentMax).fillMaxWidth()

/**
 * 訂單清單：搜尋、狀態與篩選，以及依日期分組的訂單
 *
 * @param state 訂單清單的狀態
 * @param timeZone 裝置目前的時區；日期標題使用分組當時的時區
 * @param onIntent 送出畫面的意圖
 * @param onOrderClick 使用者要看一筆訂單的詳情，參數是訂單編號
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun OrdersScreen(
    state: OrderListState,
    timeZone: ZoneId,
    onIntent: (OrderListIntent) -> Unit,
    onOrderClick: (String) -> Unit,
    modifier: Modifier = Modifier,
) {
    // 字級放大時標題列放不下「全選」與完整的已選筆數，所以移到清單上方
    val isSelectAllInTitleBar = !usesStackedLayout()
    BLScreen(
        title = ordersTitle(state),
        modifier = modifier,
        actions = {
            if (state.isSelecting) {
                SelectionActions(state, isSelectAllInTitleBar, onIntent)
            } else {
                ListActions(state, onIntent)
            }
        },
    ) { padding ->
        val listPadding = PaddingValues(bottom = padding.calculateBottomPadding())
        Column(
            modifier = Modifier.fillMaxSize().padding(padding - listPadding),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            if (state.isSelecting && !isSelectAllInTitleBar) {
                Box(columnModifier.padding(horizontal = LKSpacing.spacing8)) { SelectAllButton(state, onIntent) }
            }
            OrderList(state, timeZone, listPadding, onIntent, onOrderClick)
        }
    }
    OrderFilterSheet(state, onIntent)
}

/**
 * 標題；多選時是已選的筆數
 *
 * @param state 訂單清單的狀態
 * @return 標題列的文字
 */
@Composable
private fun ordersTitle(state: OrderListState): String {
    val selectedCount = state.selectedOrderIds.size
    return when {
        !state.isSelecting -> stringResource(R.string.orders_list_title)

        selectedCount == 0 -> stringResource(R.string.orders_edit_label_select_orders)

        else -> pluralStringResource(
            R.plurals.orders_batch_message_selected_count,
            selectedCount,
            formatCount(selectedCount),
        )
    }
}

/**
 * 一般時標題列的筆數、更多選單與新增
 *
 * @param state 訂單清單的狀態
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun ListActions(state: OrderListState, onIntent: (OrderListIntent) -> Unit) {
    if (state.loadState == OrderListLoadState.LOADED) OrderCount(state.rows.size)
    OrdersMenuButton(
        icon = BLIcons.MoreVert,
        label = stringResource(R.string.orders_detail_label_more_actions),
        items = listOf(
            LKMenuItem.Action(
                label = stringResource(R.string.orders_list_label_ai_summary),
                onSelect = { onIntent(OrderListIntent.AiSummaryTapped) },
                icon = BLIcons.Sparkles,
                isEnabled = state.sections.isNotEmpty(),
            ),
            LKMenuItem.Action(
                label = stringResource(R.string.orders_list_label_select_orders),
                onSelect = { onIntent(OrderListIntent.SelectionModeToggled) },
                icon = BLIcons.MultiSelect,
                isEnabled = state.options.hasOrders,
            ),
        ),
    )
    BLIconButton(
        icon = LKIcons.Plus,
        label = stringResource(R.string.orders_edit_label_add_order),
        onClick = { onIntent(OrderListIntent.NewOrderTapped) },
    )
}

/**
 * 列出的訂單筆數，和 iOS 一樣沒有千分位；朗讀時加上單位與千分位
 *
 * @param count 筆數
 */
@Composable
private fun OrderCount(count: Int) {
    val description = pluralStringResource(R.plurals.dashboard_overview_label_order_count, count, formatCount(count))
    Text(
        text = count.toString(),
        modifier = Modifier
            .padding(horizontal = LKSpacing.spacing8)
            .semantics { contentDescription = description },
        color = LKTheme.colors.textSecondary,
        style = LKTheme.typography.subhead.copy(fontWeight = FontWeight.Medium),
    )
}

/**
 * 多選時標題列的全選、批次改狀態與完成
 *
 * @param state 訂單清單的狀態
 * @param isShowingSelectAll 是否有全選；字級放大時全選在清單上方
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun SelectionActions(
    state: OrderListState,
    isShowingSelectAll: Boolean,
    onIntent: (OrderListIntent) -> Unit,
) {
    if (isShowingSelectAll) SelectAllButton(state, onIntent)
    OrdersMenuButton(
        icon = BLIcons.ChangeStatus,
        label = stringResource(R.string.orders_general_label_change_status),
        items = state.batchTargetStatuses.map { option ->
            LKMenuItem.Action(
                label = stringResource(option.status.titleId),
                onSelect = { onIntent(OrderListIntent.BatchStatusSelected(option.status)) },
            )
        },
        enabled = state.selectedOrderIds.isNotEmpty(),
    )
    BLPlainButton(
        label = stringResource(R.string.common_action_button_done),
        onClick = { onIntent(OrderListIntent.SelectionModeToggled) },
    )
}

/**
 * 多選時的全選，已經全部選取時是清除
 *
 * @param state 訂單清單的狀態
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun SelectAllButton(state: OrderListState, onIntent: (OrderListIntent) -> Unit) {
    if (state.isAllSelected) {
        BLPlainButton(
            label = stringResource(R.string.common_action_button_clear),
            onClick = { onIntent(OrderListIntent.SelectionCleared) },
        )
    } else {
        BLPlainButton(
            label = stringResource(R.string.orders_list_label_select_all),
            onClick = { onIntent(OrderListIntent.SelectAllTapped) },
        )
    }
}

/**
 * 標題列裡展開選單的圖示按鈕，選了任何一項都會收起選單
 *
 * @param icon 圖示
 * @param label 朗讀的名稱
 * @param items 選單的項目
 * @param enabled 是否可以點擊
 */
@Composable
internal fun OrdersMenuButton(
    icon: ImageVector,
    label: String,
    items: List<LKMenuItem>,
    enabled: Boolean = true,
) {
    var isExpanded by remember { mutableStateOf(false) }
    Box {
        BLIconButton(icon, label, onClick = { isExpanded = true }, enabled = enabled)
        BLMenu(isExpanded, items, onClose = { isExpanded = false })
    }
}

/**
 * 篩選的操作與訂單；讀取中、失敗與沒有符合的訂單時，篩選仍可以使用
 *
 * 沒有符合的訂單時，空狀態在篩選下方看得到的範圍置中；放不下時隨清單捲動
 *
 * @param state 訂單清單的狀態
 * @param timeZone 裝置目前的時區
 * @param contentPadding 清單最後面避開系統列的距離
 * @param onIntent 送出畫面的意圖
 * @param onOrderClick 使用者要看一筆訂單的詳情
 */
@Composable
private fun OrderList(
    state: OrderListState,
    timeZone: ZoneId,
    contentPadding: PaddingValues,
    onIntent: (OrderListIntent) -> Unit,
    onOrderClick: (String) -> Unit,
) {
    val isEmpty = state.loadState == OrderListLoadState.LOADED && state.sections.isEmpty()
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val visibleHeight = maxHeight - contentPadding.calculateBottomPadding()
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = contentPadding,
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            item(key = "controls") {
                // 空狀態和篩選放在同一項才能分配剩下的高度；篩選的位置不變，搜尋欄不會失去焦點
                Column(
                    modifier = if (isEmpty) columnModifier.heightIn(min = visibleHeight) else columnModifier,
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    OrderFilterControls(state, onIntent)
                    if (isEmpty) CenteredEmptyOrders()
                }
            }
            when (state.loadState) {
                OrderListLoadState.LOADING -> item(key = "loading") { LoadingOrders(columnModifier) }

                OrderListLoadState.FAILED -> item(key = "failure") {
                    OrdersLoadFailure(onRetry = { onIntent(OrderListIntent.RetryRequested) }, columnModifier)
                }

                OrderListLoadState.LOADED -> orderSections(state, timeZone, onIntent, onOrderClick)
            }
            // 空狀態已經用滿看得到的高度，再加留白會多出可以捲動的空白
            if (!isEmpty) item(key = "bottom") { Spacer(Modifier.height(LKSpacing.spacing32)) }
        }
    }
}

/** 沒有符合的訂單，放在這一欄剩下高度的中間 */
@Composable
private fun ColumnScope.CenteredEmptyOrders() {
    Spacer(Modifier.weight(1f))
    LKEmptyState(
        title = stringResource(R.string.orders_list_label_no_matching_orders),
        message = stringResource(R.string.orders_list_message_try_changing_search),
        icon = BLIcons.Tray,
    )
    Spacer(Modifier.weight(1f))
}

/**
 * 依日期分組的訂單，每組是一張卡片
 *
 * @param state 訂單清單的狀態
 * @param timeZone 裝置目前的時區
 * @param onIntent 送出畫面的意圖
 * @param onOrderClick 使用者要看一筆訂單的詳情
 */
private fun LazyListScope.orderSections(
    state: OrderListState,
    timeZone: ZoneId,
    onIntent: (OrderListIntent) -> Unit,
    onOrderClick: (String) -> Unit,
) {
    val rowModifier = columnModifier.padding(horizontal = LKSpacing.spacing16)
    val sectionZone = zoneIdOrNull(state.timeZoneId)
    // 一般與多選的列版面不同，不互相重用
    val rowContentType = if (state.isSelecting) "selectableOrder" else "order"
    state.sections.forEachIndexed { sectionIndex, section ->
        item(key = "section/${section.kind}/${section.dayStartEpochMillis}", contentType = "sectionTitle") {
            SectionTitle(section, sectionZone, isFirst = sectionIndex == 0, rowModifier)
        }
        itemsIndexed(
            items = section.rows,
            key = { _, row -> "order/${row.id}" },
            contentType = { _, _ -> rowContentType },
        ) { index, row ->
            Column(rowModifier.cardRow(index, section.rows.lastIndex)) {
                if (state.isSelecting) {
                    SelectableOrderRow(
                        row = row,
                        isSelected = row.id in state.selectedOrderIds,
                        timeZone = timeZone,
                        onToggle = { onIntent(OrderListIntent.OrderSelectionToggled(row.id)) },
                    )
                } else {
                    OrderRow(
                        row = row,
                        timeZone = timeZone,
                        onClick = { onOrderClick(row.id) },
                        onMerge = { onIntent(OrderListIntent.MergeOrderTapped(row.id)) },
                        onDelete = { onIntent(OrderListIntent.DeleteOrderTapped(row.id)) },
                    )
                }
                if (index < section.rows.lastIndex) {
                    val inset = if (state.isSelecting) selectionInset else LKSpacing.spacing0
                    BLRowDivider(startIndent = orderRowDividerInset + inset)
                }
            }
        }
    }
}

/**
 * 一組訂單的日期
 *
 * @param section 同一天的訂單
 * @param timeZone 分組當時的時區；不認得時為 `null`，日期顯示「—」
 * @param isFirst 是不是清單的第一組，前面不需要再留空白
 * @param modifier 套用在文字的 modifier
 */
@Composable
private fun SectionTitle(
    section: OrderListSection,
    timeZone: ZoneId?,
    isFirst: Boolean,
    modifier: Modifier,
) {
    val day = section.dayStartEpochMillis
    Text(
        text = when (section.kind) {
            OrderListSectionKind.TODAY -> stringResource(R.string.common_date_today)
            OrderListSectionKind.YESTERDAY -> stringResource(R.string.common_date_yesterday)
            OrderListSectionKind.SAME_YEAR -> formatDate(day, DateStyle.DAY_TITLE, timeZone, currentLocale)
            OrderListSectionKind.OTHER_YEAR -> formatDate(day, DateStyle.DAY_TITLE_WITH_YEAR, timeZone, currentLocale)
        },
        modifier = modifier
            .padding(top = if (isFirst) LKSpacing.spacing0 else LKSpacing.spacing12, bottom = LKSpacing.spacing8)
            .semantics { heading() },
        color = LKTheme.colors.textSecondary,
        style = LKTheme.typography.footnote.copy(fontWeight = FontWeight.SemiBold),
    )
}

/**
 * 一筆訂單；點擊看詳情，長按展開選單，輔助功能不必長按也能直接執行選單的動作
 *
 * @param row 要顯示的訂單
 * @param timeZone 裝置目前的時區
 * @param onClick 使用者點了這一列
 * @param onMerge 使用者要合併這筆訂單，可以合併時才有這個動作
 * @param onDelete 使用者要刪除這筆訂單
 */
@Composable
private fun OrderRow(
    row: OrderListRow,
    timeZone: ZoneId,
    onClick: () -> Unit,
    onMerge: () -> Unit,
    onDelete: () -> Unit,
) {
    var isMenuExpanded by remember { mutableStateOf(false) }
    val merge = LKMenuItem.Action(stringResource(R.string.orders_detail_label_merge_orders), onMerge, BLIcons.Merge)
    val delete = LKMenuItem.Action(
        label = stringResource(R.string.orders_detail_label_delete_order),
        onSelect = onDelete,
        icon = BLIcons.Trash,
        isDanger = true,
    )
    val items = if (row.canMerge) listOf(merge, delete) else listOf(delete)
    Box {
        OrderRowContent(
            row = row,
            timeZone = timeZone,
            modifier = Modifier
                .combinedClickable(
                    role = Role.Button,
                    onLongClickLabel = stringResource(R.string.orders_detail_label_more_actions),
                    onLongClick = { isMenuExpanded = true },
                    onClick = onClick,
                ).semantics {
                    customActions = items.map { item ->
                        CustomAccessibilityAction(item.label) {
                            item.onSelect()
                            true
                        }
                    }
                },
        )
        Box(Modifier.align(Alignment.BottomEnd)) {
            BLMenu(isMenuExpanded, items, onClose = { isMenuExpanded = false })
        }
    }
}

/**
 * 多選中的一筆訂單，整列是一個核取方塊
 *
 * @param row 要顯示的訂單
 * @param isSelected 是否勾選
 * @param timeZone 裝置目前的時區
 * @param onToggle 使用者勾選或取消
 */
@Composable
private fun SelectableOrderRow(
    row: OrderListRow,
    isSelected: Boolean,
    timeZone: ZoneId,
    onToggle: () -> Unit,
) {
    val amounts = formatRevenueAndProfit(row.revenue, row.profit, currentLocale)
    Box(contentAlignment = Alignment.CenterStart) {
        OrderRowContent(
            row = row,
            timeZone = timeZone,
            modifier = Modifier
                .toggleable(value = isSelected, role = Role.Checkbox, onValueChange = { onToggle() })
                .semantics {
                    // 狀態有文字時，TalkBack 不朗讀是否勾選，所以金額改由說明朗讀
                    stateDescription = ""
                    contentDescription = amounts
                }.padding(start = selectionInset),
        )
        Icon(
            imageVector = if (isSelected) BLIcons.CheckCircleFilled else BLIcons.CircleOutline,
            contentDescription = null,
            modifier = Modifier.padding(start = LKSpacing.spacing16).size(LKSize.iconLg),
            tint = if (isSelected) LKTheme.colors.brand else LKTheme.colors.borderControl,
        )
    }
}

/**
 * 清單共用的訂單列；日期已經在分組的標題，不再顯示
 *
 * @param row 要顯示的訂單
 * @param timeZone 裝置目前的時區
 * @param modifier 點擊或勾選的行為
 */
@Composable
private fun OrderRowContent(
    row: OrderListRow,
    timeZone: ZoneId,
    modifier: Modifier,
) {
    BLOrderRow(
        customerName = row.customerName,
        orderedAtEpochMillis = row.orderedAtEpochMillis,
        itemSummary = row.itemSummary,
        categories = row.categories,
        trailing = OrderRowTrailing.StatusAndProfit(row.status, row.revenue, row.profit),
        timeZone = timeZone,
        modifier = Modifier.testTag(BLTestTags.order(row.id)).then(modifier),
        isShowingDate = false,
    )
}

/**
 * 第一次讀取或重試中
 *
 * @param modifier 套用在整個區塊的 modifier
 */
@Composable
private fun LoadingOrders(modifier: Modifier) {
    Column(
        modifier = modifier.padding(LKSpacing.spacing16),
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        LKSpinner(contentDescription = stringResource(R.string.common_action_label_loading))
        Text(
            text = stringResource(R.string.orders_list_label_load_orders),
            color = LKTheme.colors.textSecondary,
            style = LKTheme.typography.footnote,
        )
    }
}

/**
 * 訂單讀取失敗
 *
 * @param onRetry 使用者要重新讀取
 * @param modifier 套用在整個區塊的 modifier
 */
@Composable
private fun OrdersLoadFailure(onRetry: () -> Unit, modifier: Modifier) {
    Column(
        modifier = modifier.padding(LKSpacing.spacing16),
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(
            text = stringResource(R.string.orders_general_message_orders_load_failed),
            color = LKTheme.colors.dangerInk,
            style = LKTheme.typography.footnote,
        )
        LKButton(
            stringResource(R.string.common_action_button_retry),
            onClick = onRetry,
            variant = LKButtonVariant.Secondary,
        )
    }
}

/** 預覽使用的訂單 */
private val previewOrderRows = listOf(
    OrderListRow(
        id = "order-1",
        customerName = "林書宇",
        status = OrderStatus.CONFIRMED,
        orderedAtEpochMillis = 0,
        itemSummary = "香水 Chamo 50ml x1\n氣墊粉餅 #21 x2",
        categories = listOf("美妝"),
        revenue = "4200",
        profit = "1018",
        canMerge = true,
    ),
    OrderListRow(
        id = "order-2",
        customerName = "Mika 周",
        status = OrderStatus.SHIPPING,
        orderedAtEpochMillis = 0,
        itemSummary = null,
        categories = emptyList(),
        revenue = "5400",
        profit = "-120",
        canMerge = false,
    ),
)

/**
 * 建立預覽使用的狀態，沒有指定的都是沒有篩選、已經讀到兩筆訂單
 *
 * @param statusFilter 只列出的狀態
 * @param datePeriod 只列出的日期區間
 * @param selectedCategories 只列出的類別
 * @param loadState 讀取訂單的進度
 * @param rows 列出的訂單
 * @param isSelecting 是否在多選模式
 * @param selectedOrderIds 勾選的訂單編號
 * @param filterSheet 篩選面板
 * @return 訂單清單的狀態
 */
internal fun previewOrderListState(
    statusFilter: OrderStatus? = null,
    datePeriod: OrderListDatePeriod = OrderListDatePeriod.ALL,
    selectedCategories: Set<String> = emptySet(),
    loadState: OrderListLoadState = OrderListLoadState.LOADED,
    rows: List<OrderListRow> = previewOrderRows,
    isSelecting: Boolean = false,
    selectedOrderIds: Set<String> = emptySet(),
    filterSheet: OrderListFilterSheet? = null,
): OrderListState = OrderListState(
    searchText = "",
    statusFilter = statusFilter,
    datePeriod = datePeriod,
    selectedCategories = selectedCategories,
    selectedPaymentMethod = null,
    loadState = loadState,
    rows = rows,
    sections = listOf(OrderListSection(OrderListSectionKind.TODAY, dayStartEpochMillis = 0, rows))
        .filter { it.rows.isNotEmpty() },
    timeZoneId = ZoneOffset.UTC.id,
    options = OrderListFilterOptions(
        availableCategories = listOf("3C", "美妝", "書籍"),
        hasAvailableCategories = true,
        availablePaymentMethods = listOf("信用卡", "銀行轉帳"),
        hasOrders = rows.isNotEmpty(),
    ),
    isSelecting = isSelecting,
    selectedOrderIds = selectedOrderIds,
    isAllSelected = false,
    filterSheet = filterSheet,
    categoryPicker = null,
    deleteConfirmation = null,
    notice = null,
    isAiSummaryDisabledAlertShown = false,
    isFilterResultPending = false,
)

/** 有訂單的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun OrdersScreenPreview() {
    LKTheme { OrdersScreen(previewOrderListState(), ZoneOffset.UTC, onIntent = {}, onOrderClick = {}) }
}

/** 多選的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun OrdersScreenSelectingPreview() {
    val state = previewOrderListState(isSelecting = true, selectedOrderIds = setOf("order-1"))
    LKTheme { OrdersScreen(state, ZoneOffset.UTC, onIntent = {}, onOrderClick = {}) }
}

/** 沒有訂單的預覽 */
@PreviewLightDark
@Composable
internal fun OrdersScreenEmptyPreview() {
    val state = previewOrderListState(rows = emptyList())
    LKTheme { OrdersScreen(state, ZoneOffset.UTC, onIntent = {}, onOrderClick = {}) }
}

/** 讀取中的預覽 */
@PreviewLightDark
@Composable
internal fun OrdersScreenLoadingPreview() {
    val state = previewOrderListState(loadState = OrderListLoadState.LOADING, rows = emptyList())
    LKTheme { OrdersScreen(state, ZoneOffset.UTC, onIntent = {}, onOrderClick = {}) }
}

/** 讀取失敗的預覽 */
@PreviewLightDark
@Composable
internal fun OrdersScreenFailedPreview() {
    val state = previewOrderListState(loadState = OrderListLoadState.FAILED, rows = emptyList())
    LKTheme { OrdersScreen(state, ZoneOffset.UTC, onIntent = {}, onOrderClick = {}) }
}
