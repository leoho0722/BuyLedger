package com.leoho.buyledger.ui.lookups

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementContent
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementIntent
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementKind
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementOutput
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementState
import com.leoho.buyledger.ui.navigation.OnScreenAppeared
import com.leoho.buyledger.ui.navigation.collectStateAndOutputs
import com.leoho.buyledger.ui.navigation.storeViewModel

/**
 * 商品類別或對帳狀態的管理：持有 Store 並收集狀態；這個 Store 沒有輸出
 *
 * @param kind 要管理的主檔
 * @param makeStore 建立 Store，每次進入畫面時呼叫一次，旋轉後沿用
 * @param onBack 回到更多
 */
@Composable
fun LookupManagementRoute(
    kind: LookupManagementKind,
    makeStore: (
        LookupManagementKind,
    ) -> Store<LookupManagementState, LookupManagementIntent, LookupManagementOutput>,
    onBack: () -> Unit,
) {
    val model = storeViewModel(makeStore = { makeStore(kind) }, handleOutput = {})
    val state by model.collectStateAndOutputs()
    OnScreenAppeared {
        if (state.content.hasLoadFailed) model.store.send(LookupManagementIntent.RetryRequested)
    }
    LookupManagementScreen(kind = kind, state = state, onIntent = model.store::send, onBack = onBack)
}

/** 最近一次讀取是否失敗，不論之前有沒有讀到過 */
internal val LookupManagementContent.hasLoadFailed: Boolean
    get() = when (this) {
        LookupManagementContent.Loading -> false
        LookupManagementContent.Failed -> true
        is LookupManagementContent.Loaded -> isRefreshFailed
    }
