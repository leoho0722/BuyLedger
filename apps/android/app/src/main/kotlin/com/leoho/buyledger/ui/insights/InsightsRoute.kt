package com.leoho.buyledger.ui.insights

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.leoho.buyledger.shared.presentation.insights.InsightsIntent
import com.leoho.buyledger.shared.presentation.insights.InsightsOutput
import com.leoho.buyledger.shared.presentation.insights.InsightsState
import com.leoho.buyledger.ui.navigation.OnScreenAppeared
import com.leoho.buyledger.ui.navigation.StoreHandle

/**
 * 分析：收集狀態並回報畫面出現；Store 由根畫面持有，輸出也在那裡交給 Coordinator
 *
 * @param store 分析的 Store，離開分頁後仍存在
 */
@Composable
fun InsightsRoute(store: StoreHandle<InsightsState, InsightsIntent, InsightsOutput>) {
    val state by store.state.collectAsStateWithLifecycle()
    OnScreenAppeared { store.send(InsightsIntent.ScreenAppeared) }
    InsightsScreen(state = state, onIntent = store::send)
}
