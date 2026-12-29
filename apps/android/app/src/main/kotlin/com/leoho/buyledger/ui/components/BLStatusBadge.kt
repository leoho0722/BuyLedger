package com.leoho.buyledger.ui.components

import androidx.annotation.StringRes
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.OrderStatus
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKBadge
import io.github.leoho0722.leokit.components.LKBadgeTone
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 訂單狀態顯示的名稱 */
@get:StringRes
val OrderStatus.titleId: Int
    get() = when (this) {
        OrderStatus.QUOTING -> R.string.customers_list_label_quoting
        OrderStatus.CONFIRMED -> R.string.orders_detail_label_confirmed
        OrderStatus.PURCHASED -> R.string.common_general_label_purchased
        OrderStatus.SHIPPING -> R.string.orders_list_label_consolidating
        OrderStatus.PARTIALLY_ARRIVED -> R.string.common_general_label_partially_arrived
        OrderStatus.ARRIVED -> R.string.campaigns_detail_status_arrived
        OrderStatus.DELIVERED -> R.string.common_general_label_delivered
        OrderStatus.PICKED_UP -> R.string.common_general_label_picked_up
        OrderStatus.CANCELLED -> R.string.orders_merge_label_canceled
        OrderStatus.MERGED -> R.string.orders_list_label_merged
    }

/**
 * 訂單狀態的標記，顏色依狀態而不同，文字本身就說明狀態
 *
 * @param status 要顯示的狀態
 * @param modifier 套用在標記的 modifier
 */
@Composable
fun BLStatusBadge(status: OrderStatus, modifier: Modifier = Modifier) {
    LKBadge(label = stringResource(status.titleId), modifier = modifier, tone = status.tone, dot = true)
}

/** 訂單狀態的色調，和 iOS 相同 */
private val OrderStatus.tone: LKBadgeTone
    get() = when (this) {
        OrderStatus.QUOTING,
        OrderStatus.CONFIRMED,
        OrderStatus.PURCHASED,
        OrderStatus.SHIPPING,
        OrderStatus.ARRIVED,
        -> LKBadgeTone.Brand

        OrderStatus.PARTIALLY_ARRIVED -> LKBadgeTone.Warning

        OrderStatus.DELIVERED, OrderStatus.PICKED_UP -> LKBadgeTone.Success

        OrderStatus.CANCELLED -> LKBadgeTone.Danger

        OrderStatus.MERGED -> LKBadgeTone.Neutral
    }

/** 全部狀態的預覽 */
@PreviewLightDark
@Composable
private fun BLStatusBadgePreview() {
    LKTheme {
        Column(
            modifier = Modifier.background(LKTheme.colors.bgSurface).padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
        ) {
            OrderStatus.entries.forEach { BLStatusBadge(it) }
        }
    }
}
