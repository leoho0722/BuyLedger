package com.leoho.buyledger.ui.lookups

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementContent
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementIntent
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementOutput
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementState
import com.leoho.buyledger.ui.navigation.OnScreenAppeared
import com.leoho.buyledger.ui.navigation.collectStateAndOutputs
import com.leoho.buyledger.ui.navigation.storeViewModel

/**
 * 訂單來源的管理：持有 Store 並收集狀態；這個 Store 沒有輸出
 *
 * @param makeStore 建立 Store，每次進入畫面時呼叫一次，旋轉後沿用
 * @param onBack 回到更多
 */
@Composable
fun OrderSourcesRoute(
    makeStore: () -> Store<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput>,
    onBack: () -> Unit,
) {
    val model = storeViewModel(makeStore, handleOutput = {})
    val state by model.collectStateAndOutputs()
    OnScreenAppeared {
        if (state.content.hasLoadFailed) model.store.send(OrderSourceManagementIntent.RetryRequested)
    }
    OrderSourcesScreen(state = state, onIntent = model.store::send, onBack = onBack)
}

/** 最近一次讀取是否失敗，不論之前有沒有讀到過 */
internal val OrderSourceManagementContent.hasLoadFailed: Boolean
    get() = when (this) {
        OrderSourceManagementContent.Loading -> false
        OrderSourceManagementContent.Failed -> true
        is OrderSourceManagementContent.Loaded -> isRefreshFailed
    }
