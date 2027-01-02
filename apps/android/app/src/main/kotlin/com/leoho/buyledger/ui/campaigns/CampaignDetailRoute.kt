package com.leoho.buyledger.ui.campaigns

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailState
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListState
import com.leoho.buyledger.ui.designsystem.BLToastState
import com.leoho.buyledger.ui.navigation.CampaignsCoordinator
import com.leoho.buyledger.ui.navigation.StoreHandle
import com.leoho.buyledger.ui.navigation.collectStateAndOutputs
import com.leoho.buyledger.ui.navigation.storeViewModel
import java.time.ZoneId

/**
 * 開團詳情：持有 Store、收集狀態，並把輸出交給 Coordinator
 *
 * @param entryId 這個畫面在返回堆疊的編號，關閉時只移除自己
 * @param campaignId 顯示的開團識別碼
 * @param list 開團清單的 Store；提醒的結果由它持有，停在詳情時也要顯示
 * @param makeStore 建立詳情的 Store，參數是一開始是否只看未收款；每次進入畫面時呼叫一次，旋轉後沿用
 * @param timeZone 顯示日期的時區，改變時日期跟著更新
 * @param coordinator 開團分頁的導覽
 * @param onBack 回到開團清單
 */
@Composable
fun CampaignDetailRoute(
    entryId: Long,
    campaignId: String,
    list: StoreHandle<CampaignListState, CampaignListIntent, CampaignListOutput>,
    makeStore: (isShowingUnpaidOnly: Boolean) -> Store<CampaignDetailState, CampaignDetailIntent, CampaignDetailOutput>,
    timeZone: ZoneId,
    coordinator: CampaignsCoordinator,
    onBack: () -> Unit,
) {
    val model = storeViewModel(
        makeStore = { makeStore(coordinator.isShowingUnpaidOnly) },
        handleOutput = { coordinator.handleDetail(entryId, it) },
    )
    val state by model.collectStateAndOutputs()
    val listState by list.state.collectAsStateWithLifecycle()
    val toast = remember { BLToastState() }
    CampaignDetailScreen(
        state = state,
        timeZone = timeZone,
        toast = toast,
        onIntent = model.store::send,
        onBack = onBack,
    )
    // 詳情與表單開關的動畫期間兩個畫面都在，只由上面的那一個顯示
    if (coordinator.openDetailId == campaignId && !coordinator.isPresentingItem) {
        CampaignDialogs(
            list = listState,
            onListIntent = list::send,
            detail = state,
            onDetailIntent = model.store::send,
        )
        CampaignReminderToast(campaignReminderFeedback(listState, state), toast) {
            list.send(CampaignListIntent.ReminderFeedbackShown(it))
        }
    }
}
