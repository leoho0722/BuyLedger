package com.leoho.buyledger.ui.aisummary

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryIntent
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryOutput
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryState
import com.leoho.buyledger.ui.navigation.OnDismissRequest
import com.leoho.buyledger.ui.navigation.collectStateAndOutputs
import com.leoho.buyledger.ui.navigation.storeViewModel

/**
 * AI 摘要：持有 Store、收集狀態並交出輸出；返回鍵、下滑與點外側都由 Store 取消請求之後再關閉
 *
 * @param makeStore 建立 Store，建立後立刻開始產生摘要，所以每次開啟只呼叫一次，旋轉後沿用
 * @param onOutput 處理 Store 的輸出；壽命比畫面長，只能使用 Coordinator
 */
@Composable
fun AISummaryRoute(
    makeStore: () -> Store<AISummaryState, AISummaryIntent, AISummaryOutput>,
    onOutput: (AISummaryOutput) -> Unit,
) {
    val model = storeViewModel(makeStore, handleOutput = onOutput)
    val state by model.collectStateAndOutputs()
    OnDismissRequest { model.store.send(AISummaryIntent.CloseTapped) }
    AISummarySheet(state = state, onIntent = model.store::send)
}
