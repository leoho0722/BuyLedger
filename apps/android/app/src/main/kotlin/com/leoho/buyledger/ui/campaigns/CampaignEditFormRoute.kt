package com.leoho.buyledger.ui.campaigns

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.campaigns.CampaignEditFormIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignEditFormOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignEditFormState
import com.leoho.buyledger.ui.navigation.CampaignsCoordinator
import com.leoho.buyledger.ui.navigation.OnDismissRequest
import com.leoho.buyledger.ui.navigation.collectStateAndOutputs
import com.leoho.buyledger.ui.navigation.storeViewModel
import java.time.ZoneId

/**
 * 新增與編輯開團的表單：持有 Store、收集狀態，並把輸出交給 Coordinator
 *
 * 返回鍵與返回手勢都先問 Store，有修改時由它要求確認
 *
 * @param entryId 這個表單在返回堆疊的編號，關閉時只移除自己
 * @param makeStore 建立表單的 Store，開啟時呼叫一次，旋轉後沿用
 * @param timeZone 顯示與選擇日期的時區
 * @param coordinator 開團分頁的導覽
 */
@Composable
fun CampaignEditFormRoute(
    entryId: Long,
    makeStore: () -> Store<CampaignEditFormState, CampaignEditFormIntent, CampaignEditFormOutput>,
    timeZone: ZoneId,
    coordinator: CampaignsCoordinator,
) {
    val model = storeViewModel(makeStore, handleOutput = { coordinator.handleForm(entryId, it) })
    val state by model.collectStateAndOutputs()
    OnDismissRequest { model.store.send(CampaignEditFormIntent.CloseRequested) }
    CampaignEditFormScreen(state = state, timeZone = timeZone, onIntent = model.store::send)
}
