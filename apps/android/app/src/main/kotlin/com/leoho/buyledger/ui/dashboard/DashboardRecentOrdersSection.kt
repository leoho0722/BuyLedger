package com.leoho.buyledger.ui.dashboard

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.dashboard.RecentOrderItem
import com.leoho.buyledger.ui.components.BLOrderRow
import com.leoho.buyledger.ui.components.OrderRowTrailing
import com.leoho.buyledger.ui.components.orderRowDividerInset
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLPlainButton
import com.leoho.buyledger.ui.designsystem.BLRowDivider
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKCard
import io.github.leoho0722.leokit.components.LKEmptyState
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId
import java.time.ZoneOffset

/**
 * 最近的訂單與查看全部的按鈕；訂單只供瀏覽，要看詳情時到訂單分頁
 *
 * @param orders 最近的訂單，由新到舊；沒有時是空清單
 * @param timeZone 顯示訂單日期的時區
 * @param onViewAll 使用者點了查看全部
 * @param modifier 套用在整個區塊的 modifier
 */
@Composable
internal fun DashboardRecentOrdersSection(
    orders: List<RecentOrderItem>,
    timeZone: ZoneId,
    onViewAll: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
        RecentOrdersHeader(onViewAll)
        if (orders.isEmpty()) {
            LKEmptyState(
                title = stringResource(R.string.dashboard_overview_label_no_orders),
                modifier = Modifier.fillMaxWidth(),
                message = stringResource(R.string.dashboard_overview_message_create_first_order),
                icon = BLIcons.Tray,
                compact = true,
            )
        } else {
            LKCard(Modifier.fillMaxWidth(), flush = true) {
                orders.forEachIndexed { index, order ->
                    BLOrderRow(
                        customerName = order.customerName,
                        orderedAtEpochMillis = order.orderedAtEpochMillis,
                        itemSummary = order.itemSummary,
                        categories = order.categories,
                        trailing = OrderRowTrailing.StatusAndProfit(order.status, order.revenue, order.profit),
                        timeZone = timeZone,
                    )
                    if (index < orders.lastIndex) BLRowDivider(startIndent = orderRowDividerInset)
                }
            }
        }
    }
}

/**
 * 標題與查看全部；字級放大時按鈕移到標題下方
 *
 * @param onViewAll 使用者點了查看全部
 */
@Composable
private fun RecentOrdersHeader(onViewAll: () -> Unit) {
    if (usesStackedLayout()) {
        RecentOrdersTitle()
        ViewAllButton(onViewAll)
    } else {
        Row(verticalAlignment = Alignment.CenterVertically) {
            RecentOrdersTitle(Modifier.weight(1f))
            ViewAllButton(onViewAll)
        }
    }
}

/**
 * 區塊的標題
 *
 * @param modifier 套用在文字的 modifier
 */
@Composable
private fun RecentOrdersTitle(modifier: Modifier = Modifier) {
    Text(
        text = stringResource(R.string.dashboard_overview_label_recent_orders),
        modifier = modifier.semantics { heading() },
        color = LKTheme.colors.textPrimary,
        style = LKTheme.typography.title3.copy(fontWeight = FontWeight.Bold),
    )
}

/**
 * 切換到訂單分頁的按鈕
 *
 * @param onClick 使用者點了按鈕
 */
@Composable
private fun ViewAllButton(onClick: () -> Unit) {
    BLPlainButton(
        label = stringResource(R.string.dashboard_overview_label_view_all),
        onClick = onClick,
    )
}

/** 有訂單與沒有訂單的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun DashboardRecentOrdersSectionPreview() {
    LKTheme {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing24)) {
            DashboardRecentOrdersSection(previewRecentOrders, ZoneOffset.UTC, onViewAll = {})
            DashboardRecentOrdersSection(emptyList(), ZoneOffset.UTC, onViewAll = {})
        }
    }
}
