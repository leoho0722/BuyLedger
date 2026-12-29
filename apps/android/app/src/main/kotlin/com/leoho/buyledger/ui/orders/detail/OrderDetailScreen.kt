package com.leoho.buyledger.ui.orders.detail

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.presentation.OrderStatusOption
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailCardless
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailContent
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailCostBreakdown
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailCostComponent
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailCostKind
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailData
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailFinancials
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailIntent
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailItem
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailState
import com.leoho.buyledger.ui.components.titleId
import com.leoho.buyledger.ui.designsystem.BLCenteredContent
import com.leoho.buyledger.ui.designsystem.BLDelayedSpinner
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLLoadFailure
import com.leoho.buyledger.ui.designsystem.BLScreen
import com.leoho.buyledger.ui.designsystem.BLScreenLeading
import com.leoho.buyledger.ui.orders.list.OrdersMenuButton
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKMenuItem
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId

/**
 * 一筆訂單的內容，標題列有更新狀態與更多操作；讀到訂單之前標題是空白的，也沒有操作
 *
 * @param state 訂單詳情的狀態
 * @param timeZone 顯示訂單日期的時區
 * @param onIntent 送出畫面的意圖
 * @param onBack 回到上一層
 * @param modifier 套用在整個畫面的 modifier
 */
@Composable
fun OrderDetailScreen(
    state: OrderDetailState,
    timeZone: ZoneId,
    onIntent: (OrderDetailIntent) -> Unit,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val order = (state.content as? OrderDetailContent.Loaded)?.detail
    BLScreen(
        title = order?.customerName.orEmpty(),
        modifier = modifier,
        leading = BLScreenLeading.Back(onBack),
        actions = {
            if (order != null) {
                StatusMenu(order, isEnabled = !state.isSaving, onIntent)
                MoreMenu(canMerge = order.canMerge, canDelete = !state.isSaving, onIntent)
            }
        },
    ) { padding ->
        when (val content = state.content) {
            OrderDetailContent.Loading -> BLCenteredContent(padding) { BLDelayedSpinner() }

            OrderDetailContent.Failed -> BLCenteredContent(padding) {
                BLLoadFailure(
                    title = stringResource(R.string.common_ui_label_unable_load),
                    message = stringResource(R.string.orders_general_message_orders_loaded_try),
                    onRetry = { onIntent(OrderDetailIntent.RetryRequested) },
                )
            }

            is OrderDetailContent.Loaded -> OrderSections(content.detail, timeZone, padding)
        }
    }
}

/**
 * 更新狀態的選單，目前的狀態有勾選
 *
 * @param order 訂單的內容
 * @param isEnabled 是否可以更改，另一個寫入還沒完成時不行
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun StatusMenu(
    order: OrderDetailData,
    isEnabled: Boolean,
    onIntent: (OrderDetailIntent) -> Unit,
) {
    OrdersMenuButton(
        icon = BLIcons.ChangeStatus,
        label = stringResource(R.string.orders_detail_label_update_status),
        items = order.statusOptions.map { option ->
            LKMenuItem.Action(
                label = stringResource(option.status.titleId),
                onSelect = { onIntent(OrderDetailIntent.StatusSelected(option.status)) },
                isChecked = option.status == order.status,
            )
        },
        enabled = isEnabled,
    )
}

/**
 * 合併、編輯與刪除的選單
 *
 * @param canMerge 是否提供合併
 * @param canDelete 是否可以刪除，另一個寫入還沒完成時不行
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun MoreMenu(
    canMerge: Boolean,
    canDelete: Boolean,
    onIntent: (OrderDetailIntent) -> Unit,
) {
    val merge = LKMenuItem.Action(
        label = stringResource(R.string.orders_detail_label_merge_orders),
        onSelect = { onIntent(OrderDetailIntent.MergeTapped) },
        icon = BLIcons.Merge,
    )
    val edit = LKMenuItem.Action(
        label = stringResource(R.string.common_action_button_edit),
        onSelect = { onIntent(OrderDetailIntent.EditTapped) },
        icon = BLIcons.Pencil,
    )
    val delete = LKMenuItem.Action(
        label = stringResource(R.string.common_action_button_delete),
        onSelect = { onIntent(OrderDetailIntent.DeleteTapped) },
        icon = BLIcons.Trash,
        isDanger = true,
        isEnabled = canDelete,
    )
    OrdersMenuButton(
        icon = BLIcons.MoreVert,
        label = stringResource(R.string.orders_detail_label_more_actions),
        items = listOfNotNull(merge.takeIf { canMerge }, edit, LKMenuItem.Separator, delete),
    )
}

/**
 * 訂單的各個區塊，沒有內容的區塊不顯示
 *
 * @param order 訂單的內容
 * @param timeZone 顯示訂單日期的時區
 * @param contentPadding 避開標題列與系統列的距離
 */
@Composable
private fun OrderSections(
    order: OrderDetailData,
    timeZone: ZoneId,
    contentPadding: PaddingValues,
) {
    Box(
        modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(contentPadding),
        contentAlignment = Alignment.TopCenter,
    ) {
        Column(
            modifier = Modifier.widthIn(max = LKSize.contentMax).fillMaxWidth().padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16),
        ) {
            OrderHeader(order, timeZone)
            OrderSourceCard(order.orderSource, order.categories, order.campaignNames)
            OrderFinancialsCard(order.financials)
            order.cardless?.let { OrderCardlessCard(it) }
            order.costBreakdown?.let { OrderCostBreakdownCard(it) }
            if (order.items.isNotEmpty()) OrderItemsSection(order.items, order.currencyCode)
            order.notes?.let { OrderNotesSection(it) }
        }
    }
}

/** 預覽使用的訂單，每個區塊都有內容 */
internal val previewOrderDetail = OrderDetailData(
    id = "BL-2604-018",
    displayId = "2604-018",
    customerName = "林書宇",
    status = OrderStatus.SHIPPING,
    dateEpochMillis = 1_777_161_600_000,
    currencyCode = "KRW",
    orderSource = "蝦皮",
    categories = listOf("美妝", "服飾"),
    campaignNames = emptyList(),
    financials = OrderDetailFinancials(
        revenue = "11800",
        totalCost = "9292",
        fees = "177",
        profit = "2331",
        isProfitNegative = false,
        margin = "0.1975",
    ),
    cardless = OrderDetailCardless(deductionAmount = "300", supplementAmount = "120"),
    costBreakdown = OrderDetailCostBreakdown(
        totalCost = "9469",
        components = listOf(
            OrderDetailCostComponent("item", OrderDetailCostKind.ITEM_COST, feeName = null, "8892", feeIndex = null),
            OrderDetailCostComponent("tw", OrderDetailCostKind.DOMESTIC_SHIPPING, feeName = null, "80", null),
            OrderDetailCostComponent("intl", OrderDetailCostKind.INTERNATIONAL_SHIPPING, feeName = null, "320", null),
            OrderDetailCostComponent("fee", OrderDetailCostKind.FEE, feeName = "刷卡手續費", "177", feeIndex = 0),
        ),
    ),
    items = listOf(
        OrderDetailItem(id = "1", name = "保濕精華液", quantity = 2, subtotal = "86000"),
        OrderDetailItem(id = "2", name = "針織外套", quantity = 1, subtotal = "129000"),
    ),
    notes = "外盒要保留",
    statusOptions = listOf(OrderStatus.SHIPPING, OrderStatus.ARRIVED).map(::OrderStatusOption),
    canMerge = true,
)

/** 每個區塊都有內容的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun OrderDetailScreenPreview() {
    LKTheme {
        OrderDetailScreen(
            state = previewDetailState(OrderDetailContent.Loaded(previewOrderDetail)),
            timeZone = ZoneId.of("Asia/Taipei"),
            onIntent = {},
            onBack = {},
        )
    }
}

/** 讀取失敗的預覽 */
@Preview
@Composable
internal fun OrderDetailScreenFailedPreview() {
    LKTheme {
        OrderDetailScreen(
            state = previewDetailState(OrderDetailContent.Failed),
            timeZone = ZoneId.of("Asia/Taipei"),
            onIntent = {},
            onBack = {},
        )
    }
}

/**
 * 預覽使用的狀態
 *
 * @param content 畫面要顯示的內容
 * @return 沒有確認框與通知的狀態
 */
private fun previewDetailState(content: OrderDetailContent): OrderDetailState = OrderDetailState(
    content = content,
    isSaving = false,
    isConfirmingDeletion = false,
    notice = null,
    isClosing = false,
)
