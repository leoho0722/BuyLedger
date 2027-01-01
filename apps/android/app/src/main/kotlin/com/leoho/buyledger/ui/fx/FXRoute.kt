package com.leoho.buyledger.ui.fx

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.fx.FXIntent
import com.leoho.buyledger.shared.presentation.fx.FXOutput
import com.leoho.buyledger.shared.presentation.fx.FXState
import com.leoho.buyledger.ui.navigation.OnScreenAppeared
import com.leoho.buyledger.ui.navigation.collectStateAndOutputs
import com.leoho.buyledger.ui.navigation.storeViewModel
import java.time.ZoneId

/**
 * 匯率工具：持有 Store 並收集狀態；這個 Store 沒有輸出
 *
 * @param makeStore 建立匯率工具的 Store，每次進入畫面時呼叫一次，旋轉後沿用
 * @param timeZone 顯示匯率時間的時區
 * @param onBack 回到更多
 */
@Composable
fun FXRoute(
    makeStore: () -> Store<FXState, FXIntent, FXOutput>,
    timeZone: ZoneId,
    onBack: () -> Unit,
) {
    val model = storeViewModel(makeStore, handleOutput = {})
    val state by model.collectStateAndOutputs()
    OnScreenAppeared { model.store.send(FXIntent.ScreenAppeared) }
    FXScreen(content = state.content, timeZone = timeZone, onIntent = model.store::send, onBack = onBack)
}
