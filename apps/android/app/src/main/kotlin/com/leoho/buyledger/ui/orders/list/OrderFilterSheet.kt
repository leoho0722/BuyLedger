package com.leoho.buyledger.ui.orders.list

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.orderlist.OrderListCategoryGroup
import com.leoho.buyledger.shared.presentation.orderlist.OrderListCategoryGroupKind
import com.leoho.buyledger.shared.presentation.orderlist.OrderListDatePeriod
import com.leoho.buyledger.shared.presentation.orderlist.OrderListFilterSheet
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.orderlist.OrderListState
import com.leoho.buyledger.ui.designsystem.BLConfirmDialog
import com.leoho.buyledger.ui.designsystem.BLDialogAction
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLMenuRow
import com.leoho.buyledger.ui.designsystem.BLPlainButton
import com.leoho.buyledger.ui.designsystem.BLSectionHeader
import com.leoho.buyledger.ui.designsystem.BLSheet
import com.leoho.buyledger.ui.designsystem.BLSheetAction
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 篩選面板：日期、付款方式與類別先記在草稿，按下套用才改變清單；有未套用的變更時，關閉前先詢問
 *
 * @param state 訂單清單的狀態，沒有開啟篩選時不顯示
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun OrderFilterSheet(state: OrderListState, onIntent: (OrderListIntent) -> Unit) {
    val title = stringResource(R.string.orders_list_label_filter)
    val applyLabel = stringResource(R.string.orders_list_button_apply)
    BLSheet(
        item = state.filterSheet,
        title = { title },
        closeLabel = stringResource(R.string.common_action_cancel),
        onDismissRequest = { onIntent(OrderListIntent.SheetCancelTapped) },
        isDismissBlocked = state.filterSheet?.hasUnappliedChanges == true,
        confirm = { BLSheetAction(applyLabel, isEnabled = true) { onIntent(OrderListIntent.SheetApplyTapped) } },
        // 展開類別時高度不跳動，類別很多時也只建立看得到的格子
        isFullHeight = true,
    ) { sheet -> FilterContent(sheet, state.options.availablePaymentMethods, onIntent) }
    // 關閉動畫期間 sheet 仍顯示最後一份內容，所以只看目前的狀態
    if (state.filterSheet?.isDiscardConfirmationShown == true) DiscardDialog(onIntent)
}

/**
 * 篩選面板的內容，整份是一個可以捲動的清單
 *
 * @param sheet 篩選的草稿
 * @param paymentMethods 可以選的付款方式，不含「全部」
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun ColumnScope.FilterContent(
    sheet: OrderListFilterSheet,
    paymentMethods: List<String>,
    onIntent: (OrderListIntent) -> Unit,
) {
    val itemModifier = Modifier
        .widthIn(max = LKSize.contentMax)
        .fillMaxWidth()
        .padding(horizontal = LKSpacing.spacing16)
    BoxWithConstraints(Modifier.weight(1f).fillMaxWidth()) {
        val columnCount = categoryColumnCount(minOf(maxWidth, LKSize.contentMax) - LKSpacing.spacing16 * 2)
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(bottom = LKSpacing.spacing24),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            item(key = "conditions") {
                Column(itemModifier) {
                    ConditionsHeader(
                        canClear = sheet.hasActiveFilters,
                        onClear = { onIntent(OrderListIntent.SheetClearTapped) },
                    )
                    ConditionRows(sheet, paymentMethods, onIntent)
                }
            }
            orderCategoryItems(sheet, columnCount, itemModifier, onIntent)
        }
    }
}

/**
 * 條件區塊的標題與清除；字級放大時清除移到標題下方
 *
 * @param canClear 是否有任何條件可以清除
 * @param onClear 使用者要清除草稿的全部條件
 */
@Composable
private fun ConditionsHeader(canClear: Boolean, onClear: () -> Unit) {
    val title = stringResource(R.string.orders_filter_label_conditions)
    if (usesStackedLayout()) {
        BLSectionHeader(title)
        ClearButton(canClear, onClear)
    } else {
        Row(verticalAlignment = Alignment.CenterVertically) {
            BLSectionHeader(title, Modifier.weight(1f))
            ClearButton(canClear, onClear)
        }
    }
}

/**
 * 清除全部條件的按鈕
 *
 * @param isEnabled 是否可以點擊
 * @param onClick 使用者點了按鈕
 */
@Composable
private fun ClearButton(isEnabled: Boolean, onClick: () -> Unit) {
    BLPlainButton(
        label = stringResource(R.string.orders_filter_button_clear_filters),
        onClick = onClick,
        enabled = isEnabled,
    )
}

/**
 * 日期區間與付款方式，各以選單單選
 *
 * @param sheet 篩選的草稿
 * @param paymentMethods 可以選的付款方式，不含「全部」
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun ConditionRows(
    sheet: OrderListFilterSheet,
    paymentMethods: List<String>,
    onIntent: (OrderListIntent) -> Unit,
) {
    val periodNames = OrderListDatePeriod.entries.associateWith { stringResource(it.titleId) }
    val allLabel = stringResource(R.string.common_action_label_all)
    BLFormSection {
        BLMenuRow(
            label = stringResource(R.string.orders_list_label_date_range),
            options = OrderListDatePeriod.entries,
            selected = sheet.datePeriod,
            displayName = { periodNames.getValue(it) },
            onSelect = { onIntent(OrderListIntent.SheetDatePeriodSelected(it)) },
        )
        BLMenuRow(
            label = stringResource(R.string.orders_list_label_payment_method),
            options = listOf<String?>(null) + paymentMethods,
            selected = sheet.selectedPaymentMethod,
            displayName = { it ?: allLabel },
            onSelect = { onIntent(OrderListIntent.SheetPaymentMethodSelected(it)) },
        )
    }
}

/**
 * 有未套用的變更時，關閉前的詢問
 *
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun DiscardDialog(onIntent: (OrderListIntent) -> Unit) {
    val title = stringResource(R.string.orders_list_label_discard_changes)
    BLConfirmDialog(
        title = title,
        message = stringResource(R.string.orders_list_message_filters_have_applied),
        actions = listOf(
            BLDialogAction(title, isDestructive = true) { onIntent(OrderListIntent.SheetDiscardConfirmed) },
        ),
        cancelLabel = stringResource(R.string.orders_list_label_keep_editing),
        onCancel = { onIntent(OrderListIntent.SheetDiscardCancelled) },
    )
}

/**
 * 預覽使用的篩選草稿，選了本月與美妝
 *
 * @param groups 要顯示的類別
 * @return 還沒套用的草稿
 */
internal fun previewFilterSheet(groups: List<OrderListCategoryGroup> = previewCategoryGroups): OrderListFilterSheet =
    OrderListFilterSheet(
        datePeriod = OrderListDatePeriod.THIS_MONTH,
        selectedCategories = setOf("美妝"),
        selectedPaymentMethod = null,
        searchText = "",
        categoryGroups = groups,
        hasUnappliedChanges = true,
        isDiscardConfirmationShown = false,
    )

/** 預覽使用的類別：開團中展開，已收單收合 */
private val previewCategoryGroups = listOf(
    OrderListCategoryGroup(
        kind = OrderListCategoryGroupKind.ONGOING,
        visibleCategories = listOf("3C", "美妝", "零食", "aespa Lemonade QQ 音樂限定禮包"),
        displayedCount = 4,
        selectedCount = 1,
        isExpanded = true,
    ),
    OrderListCategoryGroup(
        kind = OrderListCategoryGroupKind.CLOSED,
        visibleCategories = emptyList(),
        displayedCount = 2,
        selectedCount = 0,
        isExpanded = false,
    ),
)

/** 篩選面板內容的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun OrderFilterSheetPreview() {
    LKTheme {
        Column(Modifier.background(LKTheme.colors.bgCanvas)) {
            FilterContent(previewFilterSheet(), listOf("信用卡", "銀行轉帳"), onIntent = {})
        }
    }
}
