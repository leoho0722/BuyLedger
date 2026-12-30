package com.leoho.buyledger.ui.orders.merge

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import com.leoho.buyledger.platform.OrderPhotoLoader
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeIntent
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeOutput
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeState
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeStep
import com.leoho.buyledger.ui.navigation.OnDismissRequest
import com.leoho.buyledger.ui.navigation.OrdersCoordinator
import com.leoho.buyledger.ui.navigation.collectStateAndOutputs
import com.leoho.buyledger.ui.navigation.storeViewModel
import java.time.ZoneId

/**
 * 選擇要合併的訂單與保留的照片：持有 Store，並把輸出交給 Coordinator
 *
 * @param entryId 這一層在返回堆疊的識別碼，關閉或開啟確認表單時只移除這一層
 * @param makeStore 建立合併流程的 Store，每次進入畫面時呼叫一次，旋轉後沿用
 * @param timeZone 顯示訂單日期的時區
 * @param photoLoader 讀取訂單照片
 * @param coordinator 訂單分頁的導覽
 */
@Composable
fun OrderMergeRoute(
    entryId: Long,
    makeStore: () -> Store<OrderMergeState, OrderMergeIntent, OrderMergeOutput>,
    timeZone: ZoneId,
    photoLoader: OrderPhotoLoader,
    coordinator: OrdersCoordinator,
) {
    val model = storeViewModel(makeStore, handleOutput = { coordinator.handleMerge(entryId, it) })
    val state by model.collectStateAndOutputs()
    OnDismissRequest {
        val isSelectingPhotos = model.store.state.value.step is OrderMergeStep.SelectPhotos
        model.store.send(
            if (isSelectingPhotos) OrderMergeIntent.BackToCandidatesTapped else OrderMergeIntent.CancelTapped,
        )
    }
    OrderMergeScreen(
        state = state,
        timeZone = timeZone,
        loadPhoto = photoLoader::load,
        onIntent = model.store::send,
    )
}
