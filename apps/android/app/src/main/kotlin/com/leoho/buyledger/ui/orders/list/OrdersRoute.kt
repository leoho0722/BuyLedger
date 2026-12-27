package com.leoho.buyledger.ui.orders.list

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.orderlist.OrderListOutput
import com.leoho.buyledger.shared.presentation.orderlist.OrderListState
import com.leoho.buyledger.ui.navigation.OnDismissRequest
import com.leoho.buyledger.ui.navigation.OnScreenAppeared
import com.leoho.buyledger.ui.navigation.OrdersCoordinator
import com.leoho.buyledger.ui.navigation.StoreHandle
import java.time.ZoneId

/**
 * 訂單清單：收集狀態、回報畫面出現並顯示確認框與通知；Store 由根畫面持有，輸出也在那裡交給 Coordinator
 *
 * @param list 訂單清單的 Store，離開分頁後仍存在
 * @param coordinator 訂單分頁的導覽
 * @param timeZone 裝置目前的時區
 */
@Composable
fun OrdersRoute(
    list: StoreHandle<OrderListState, OrderListIntent, OrderListOutput>,
    coordinator: OrdersCoordinator,
    timeZone: ZoneId,
) {
    val state by list.state.collectAsStateWithLifecycle()
    OnScreenAppeared { list.send(OrderListIntent.ScreenAppeared) }
    if (state.isSelecting) OnDismissRequest { list.send(OrderListIntent.SelectionModeToggled) }
    OrdersScreen(state = state, timeZone = timeZone, onIntent = list::send, onOrderClick = coordinator::openDetail)
    // 詳情與表單開關的動畫期間兩個畫面都在，只由上面的那一個顯示
    if (coordinator.openDetailId == null && !coordinator.isPresentingItem) {
        OrdersDialogs(
            list = state,
            closedDetailNotice = coordinator.closedDetailNotice,
            onListIntent = list::send,
            onClosedDetailNoticeDismiss = coordinator::dismissClosedDetailNotice,
        )
    }
}
