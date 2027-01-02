package com.leoho.buyledger.ui.dashboard

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.leoho.buyledger.shared.presentation.dashboard.DashboardIntent
import com.leoho.buyledger.shared.presentation.dashboard.DashboardOutput
import com.leoho.buyledger.shared.presentation.dashboard.DashboardState
import com.leoho.buyledger.ui.navigation.OnScreenAppeared
import com.leoho.buyledger.ui.navigation.StoreHandle
import java.time.ZoneId

/**
 * 總覽：收集狀態並回報畫面出現；Store 由根畫面持有，輸出也在那裡交給 Coordinator
 *
 * @param store 總覽的 Store，離開分頁後仍存在
 * @param timeZone 顯示訂單日期的時區，改變時日期跟著更新
 */
@Composable
fun DashboardRoute(store: StoreHandle<DashboardState, DashboardIntent, DashboardOutput>, timeZone: ZoneId) {
    val state by store.state.collectAsStateWithLifecycle()
    OnScreenAppeared { store.send(DashboardIntent.ScreenAppeared) }
    DashboardScreen(content = state.content, timeZone = timeZone, onIntent = store::send)
}
