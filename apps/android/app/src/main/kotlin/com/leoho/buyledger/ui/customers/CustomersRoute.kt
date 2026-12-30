package com.leoho.buyledger.ui.customers

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.customers.CustomersIntent
import com.leoho.buyledger.shared.presentation.customers.CustomersOutput
import com.leoho.buyledger.shared.presentation.customers.CustomersState
import com.leoho.buyledger.ui.navigation.MoreCoordinator
import com.leoho.buyledger.ui.navigation.collectStateAndOutputs
import com.leoho.buyledger.ui.navigation.storeViewModel
import java.time.ZoneId

/**
 * 客戶名單：持有 Store、收集狀態，並把輸出交給 Coordinator
 *
 * 每個畫面都分成 Route 與 Screen：Route 的參數只有這個畫面用到的物件，不收整組 `AppDependencies`，
 * 看參數就知道畫面依賴什麼；Screen 只收要顯示的值與函式，預覽與測試不需要 Store
 *
 * @param makeStore 建立客戶名單的 Store，每次進入畫面時呼叫一次，旋轉後沿用
 * @param timeZone 顯示訂單日期的時區，改變時日期跟著更新
 * @param coordinator 更多分頁的導覽
 * @param onBack 回到更多
 */
@Composable
fun CustomersRoute(
    makeStore: () -> Store<CustomersState, CustomersIntent, CustomersOutput>,
    timeZone: ZoneId,
    coordinator: MoreCoordinator,
    onBack: () -> Unit,
) {
    val model = storeViewModel(makeStore, handleOutput = { coordinator.handle(it) })
    val state by model.collectStateAndOutputs()
    CustomersScreen(content = state.content, timeZone = timeZone, onIntent = model.store::send, onBack = onBack)
}
