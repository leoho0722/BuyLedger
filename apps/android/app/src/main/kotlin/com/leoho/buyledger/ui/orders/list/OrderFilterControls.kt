package com.leoho.buyledger.ui.orders.list

import androidx.annotation.StringRes
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.presentation.orderlist.OrderListDatePeriod
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.orderlist.OrderListState
import com.leoho.buyledger.ui.components.BLTestTags
import com.leoho.buyledger.ui.components.titleId
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLSearchField
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.formatCount
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKChip
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 篩選摘要各個條件之間的分隔 */
private const val SUMMARY_SEPARATOR = " · "

/**
 * 清單最上面的搜尋、狀態與篩選，跟著清單捲動；讀取中與失敗時也可以使用
 *
 * @param state 訂單清單的狀態
 * @param onIntent 送出畫面的意圖
 * @param modifier 套用在整個區塊的 modifier
 */
@Composable
internal fun OrderFilterControls(
    state: OrderListState,
    onIntent: (OrderListIntent) -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier.fillMaxWidth().padding(top = LKSpacing.spacing8, bottom = LKSpacing.spacing12),
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
    ) {
        BLSearchField(
            query = state.searchText,
            onQueryChange = { onIntent(OrderListIntent.SearchTextChanged(it)) },
            placeholder = stringResource(R.string.orders_list_placeholder_search_customers_order),
            modifier = Modifier.padding(horizontal = LKSpacing.spacing16),
        )
        StatusChips(state, onSelect = { onIntent(OrderListIntent.StatusFilterSelected(it)) })
        FilterButton(
            summary = filterSummary(state),
            isActive = state.hasActiveFilters,
            onClick = { onIntent(OrderListIntent.FilterSheetTapped) },
            modifier = Modifier.padding(horizontal = LKSpacing.spacing16),
        )
    }
}

/**
 * 狀態的篩選，單選，放不下時左右捲動
 *
 * @param state 訂單清單的狀態
 * @param onSelect 使用者選了一個狀態；`null` 是全部
 */
@Composable
private fun StatusChips(state: OrderListState, onSelect: (OrderStatus?) -> Unit) {
    Row(
        modifier = Modifier.horizontalScroll(rememberScrollState()).padding(horizontal = LKSpacing.spacing16),
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
    ) {
        LKChip(
            label = stringResource(R.string.common_action_label_all),
            onClick = { onSelect(null) },
            selected = state.statusFilter == null,
        )
        state.statusFilterOptions.forEach { option ->
            val title = stringResource(option.status.titleId)
            LKChip(
                label = title,
                onClick = { onSelect(option.status) },
                // 清單的每一列也有狀態的名稱
                modifier = Modifier.testTag(BLTestTags.filterOption(title)),
                selected = state.statusFilter == option.status,
            )
        }
    }
}

/**
 * 開啟篩選的按鈕，顯示目前的條件；有條件時換底色，並朗讀成已選取
 *
 * @param summary 目前的條件
 * @param isActive 是否有任何條件
 * @param onClick 使用者點了按鈕
 * @param modifier 套用在按鈕的 modifier
 */
@Composable
private fun FilterButton(
    summary: String,
    isActive: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = LKTheme.colors
    val contentColor = if (isActive) colors.brandInk else colors.textPrimary
    Row(
        modifier = modifier
            .fillMaxWidth()
            .clip(LKShapes.md)
            .background(if (isActive) colors.brandSubtle else colors.bgSurface)
            .border(LKSize.hairline, if (isActive) colors.brand else colors.borderStrong, LKShapes.md)
            .clickable(role = Role.Button, onClick = onClick)
            .semantics { if (isActive) selected = true }
            .heightIn(min = LKSize.tapMinAndroid)
            .padding(horizontal = LKSpacing.spacing12, vertical = LKSpacing.spacing8),
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        // 字級放大時把寬度留給文字
        if (!usesStackedLayout()) {
            Icon(
                imageVector = if (isActive) BLIcons.FilterFilled else BLIcons.Filter,
                contentDescription = null,
                modifier = Modifier.size(LKSize.iconMd),
                tint = contentColor,
            )
        }
        Text(
            text = stringResource(R.string.orders_filter_label_filter_summary, summary),
            modifier = Modifier.weight(1f),
            color = contentColor,
            style = LKTheme.typography.label,
        )
        Icon(
            imageVector = LKIcons.ChevronDown,
            contentDescription = null,
            modifier = Modifier.size(LKSize.iconMd),
            tint = contentColor,
        )
    }
}

/**
 * 目前的篩選條件，不含搜尋與狀態
 *
 * @param state 訂單清單的狀態
 * @return 依序是日期、類別與付款方式；都沒有時是「全部」
 */
@Composable
private fun filterSummary(state: OrderListState): String {
    val categories = state.selectedCategories
    return joinFilterConditions(
        period = if (state.datePeriod == OrderListDatePeriod.ALL) null else stringResource(state.datePeriod.titleId),
        categories = when (categories.size) {
            0 -> null

            1 -> categories.single()

            else -> pluralStringResource(
                R.plurals.orders_filter_label_category_count,
                categories.size,
                formatCount(categories.size),
            )
        },
        paymentMethod = state.selectedPaymentMethod,
        placeholder = stringResource(R.string.common_action_label_all),
    )
}

/**
 * 把篩選條件連成一段文字
 *
 * @param period 日期區間的名稱；沒有限制時為 `null`
 * @param categories 類別的名稱或數量；沒有限制時為 `null`
 * @param paymentMethod 付款方式的名稱；沒有限制時為 `null`
 * @param placeholder 沒有任何條件時顯示的文字
 * @return 有限制的條件，順序固定
 */
internal fun joinFilterConditions(
    period: String?,
    categories: String?,
    paymentMethod: String?,
    placeholder: String,
): String = listOfNotNull(period, categories, paymentMethod).joinToString(SUMMARY_SEPARATOR).ifEmpty { placeholder }

/** 日期區間的名稱 */
@get:StringRes
internal val OrderListDatePeriod.titleId: Int
    get() = when (this) {
        OrderListDatePeriod.ALL -> R.string.orders_general_label_all_time
        OrderListDatePeriod.THIS_WEEK -> R.string.orders_list_label_week
        OrderListDatePeriod.THIS_MONTH -> R.string.orders_list_label_month
        OrderListDatePeriod.LAST_MONTH -> R.string.orders_general_label_last_month
    }

/** 沒有條件與有條件的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun OrderFilterControlsPreview() {
    LKTheme {
        Column(Modifier.background(LKTheme.colors.bgCanvas)) {
            OrderFilterControls(previewOrderListState(), onIntent = {})
            OrderFilterControls(
                state = previewOrderListState(
                    statusFilter = OrderStatus.CONFIRMED,
                    datePeriod = OrderListDatePeriod.THIS_MONTH,
                    selectedCategories = setOf("美妝", "書籍"),
                ),
                onIntent = {},
            )
        }
    }
}
