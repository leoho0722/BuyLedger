package com.leoho.buyledger.ui.settings

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.lifecycle.viewmodel.compose.viewModel
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.settings.SettingsIntent
import com.leoho.buyledger.shared.presentation.settings.SettingsOutput
import com.leoho.buyledger.shared.presentation.settings.SettingsState
import com.leoho.buyledger.ui.navigation.MoreCoordinator
import com.leoho.buyledger.ui.navigation.OnScreenAppeared
import com.leoho.buyledger.ui.navigation.collectStateAndOutputs
import com.leoho.buyledger.ui.navigation.storeViewModel

/**
 * 設定：持有 Store，並把輸出交給 Coordinator
 *
 * @param makeStore 建立設定的 Store，每次進入畫面時呼叫一次，旋轉後沿用
 * @param coordinator 更多分頁的導覽
 * @param onBack 回到更多
 */
@Composable
fun SettingsRoute(
    makeStore: () -> Store<SettingsState, SettingsIntent, SettingsOutput>,
    coordinator: MoreCoordinator,
    onBack: () -> Unit,
) {
    val model = storeViewModel(makeStore, handleOutput = { coordinator.handle(it) })
    val state by model.collectStateAndOutputs()
    OnScreenAppeared { model.store.send(SettingsIntent.ScreenAppeared) }
    SettingsScreen(
        state = state,
        keyInput = viewModel { AIKeyInputModel() },
        onIntent = model.store::send,
        onBack = onBack,
    )
}
