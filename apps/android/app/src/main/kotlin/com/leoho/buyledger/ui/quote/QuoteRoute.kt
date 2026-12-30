package com.leoho.buyledger.ui.quote

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.quote.QuoteIntent
import com.leoho.buyledger.shared.presentation.quote.QuoteOutput
import com.leoho.buyledger.shared.presentation.quote.QuoteState
import com.leoho.buyledger.ui.navigation.OnScreenAppeared
import com.leoho.buyledger.ui.navigation.collectStateAndOutputs
import com.leoho.buyledger.ui.navigation.storeViewModel

/**
 * 報價試算：持有 Store 並收集狀態；這個 Store 沒有輸出
 *
 * @param makeStore 建立報價試算的 Store，每次進入畫面時呼叫一次，旋轉後沿用
 * @param onBack 回到更多
 */
@Composable
fun QuoteRoute(makeStore: () -> Store<QuoteState, QuoteIntent, QuoteOutput>, onBack: () -> Unit) {
    val model = storeViewModel(makeStore, handleOutput = {})
    val state by model.collectStateAndOutputs()
    OnScreenAppeared { model.store.send(QuoteIntent.ScreenAppeared) }
    QuoteScreen(content = state.content, onIntent = model.store::send, onBack = onBack)
}
