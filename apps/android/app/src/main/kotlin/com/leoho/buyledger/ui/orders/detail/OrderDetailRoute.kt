package com.leoho.buyledger.ui.orders.detail

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailIntent
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailOutput
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailState
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.orderlist.OrderListOutput
import com.leoho.buyledger.shared.presentation.orderlist.OrderListState
import com.leoho.buyledger.ui.navigation.OrdersCoordinator
import com.leoho.buyledger.ui.navigation.StoreHandle
import com.leoho.buyledger.ui.navigation.collectStateAndOutputs
import com.leoho.buyledger.ui.navigation.storeViewModel
import com.leoho.buyledger.ui.orders.list.OrdersDialogs
import java.time.ZoneId

/**
 * 訂單詳情：持有 Store、收集狀態，並把輸出交給 Coordinator
 *
 * @param entryId 這個畫面在返回堆疊的編號，關閉時只移除自己
 * @param orderId 顯示的訂單編號
 * @param list 訂單清單的 Store；清單的確認框與通知停在詳情時也要顯示
 * @param makeStore 建立詳情的 Store；每次進入畫面時呼叫一次，旋轉後沿用
 * @param timeZone 顯示日期的時區
 * @param coordinator 訂單分頁的導覽
 * @param onBack 回到訂單清單
 */
@Composable
fun OrderDetailRoute(
    entryId: Long,
    orderId: String,
    list: StoreHandle<OrderListState, OrderListIntent, OrderListOutput>,
    makeStore: () -> Store<OrderDetailState, OrderDetailIntent, OrderDetailOutput>,
    timeZone: ZoneId,
    coordinator: OrdersCoordinator,
    onBack: () -> Unit,
) {
    val model = storeViewModel(makeStore, handleOutput = { coordinator.handleDetail(entryId, it) })
    val state by model.collectStateAndOutputs()
    val listState by list.state.collectAsStateWithLifecycle()
    OrderDetailScreen(state = state, timeZone = timeZone, onIntent = model.store::send, onBack = onBack)
    // 詳情與表單開關的動畫期間兩個畫面都在，只由上面的那一個顯示
    if (coordinator.openDetailId == orderId && !coordinator.isPresentingItem) {
        OrdersDialogs(
            list = listState,
            closedDetailNotice = coordinator.closedDetailNotice,
            onListIntent = list::send,
            onClosedDetailNoticeDismiss = coordinator::dismissClosedDetailNotice,
            detail = state,
            onDetailIntent = model.store::send,
        )
    }
}
