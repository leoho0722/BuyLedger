package com.leoho.buyledger.ui.campaigns

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListState
import com.leoho.buyledger.ui.designsystem.BLToastState
import com.leoho.buyledger.ui.navigation.CampaignsCoordinator
import com.leoho.buyledger.ui.navigation.OnScreenAppeared
import com.leoho.buyledger.ui.navigation.StoreHandle

/**
 * 開團清單：讀取常駐的 Store，並顯示確認框、通知與提醒完成的訊息；輸出由持有它的 Coordinator 處理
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
    val toast = remember { BLToastState() }
    CampaignListScreen(state = state, toast = toast, onIntent = list::send)
    // 詳情與表單開關的動畫期間兩個畫面都在，只由上面的那一個顯示
    if (coordinator.openDetailId == null && !coordinator.isPresentingItem) {
        CampaignDialogs(list = state, onListIntent = list::send)
        CampaignReminderToast(campaignReminderFeedback(state, detail = null), toast) {
            list.send(CampaignListIntent.ReminderFeedbackShown(it))
        }
    }
}
