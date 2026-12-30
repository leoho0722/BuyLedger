package com.leoho.buyledger.ui.aisummary

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.aisummary.AiSummaryIntent
import com.leoho.buyledger.shared.presentation.aisummary.AiSummaryOutput
import com.leoho.buyledger.shared.presentation.aisummary.AiSummaryState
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
fun AiSummaryRoute(
    makeStore: () -> Store<AiSummaryState, AiSummaryIntent, AiSummaryOutput>,
    onOutput: (AiSummaryOutput) -> Unit,
) {
    val model = storeViewModel(makeStore, handleOutput = onOutput)
    val state by model.collectStateAndOutputs()
    OnDismissRequest { model.store.send(AiSummaryIntent.CloseTapped) }
    AiSummarySheet(state = state, onIntent = model.store::send)
}
