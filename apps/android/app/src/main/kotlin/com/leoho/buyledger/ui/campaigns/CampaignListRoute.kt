package com.leoho.buyledger.ui.campaigns

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListState
import com.leoho.buyledger.ui.navigation.CampaignsCoordinator
import com.leoho.buyledger.ui.navigation.OnScreenAppeared
import com.leoho.buyledger.ui.navigation.StoreHandle

/**
 * 開團清單：讀取常駐的 Store，並顯示確認框與通知；輸出由持有它的 Coordinator 處理
 *
 * @param list 開團清單的 Store，壽命和資料可以使用的期間相同
 * @param coordinator 開團分頁的導覽
 */
@Composable
fun CampaignListRoute(
    list: StoreHandle<CampaignListState, CampaignListIntent, CampaignListOutput>,
    coordinator: CampaignsCoordinator,
) {
    val state by list.state.collectAsStateWithLifecycle()
    OnScreenAppeared { list.send(CampaignListIntent.ScreenAppeared) }
    CampaignListScreen(state = state, onIntent = list::send)
    // 詳情與表單開關的動畫期間兩個畫面都在，只由上面的那一個顯示
    if (coordinator.openDetailId == null && !coordinator.isPresentingItem) {
        CampaignDialogs(list = state, onListIntent = list::send)
    }
}
