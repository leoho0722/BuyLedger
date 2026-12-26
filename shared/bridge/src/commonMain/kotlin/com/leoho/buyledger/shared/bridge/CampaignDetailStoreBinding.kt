package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailState
import com.leoho.buyledger.shared.presentation.campaigns.makeCampaignDetailStore
import org.koin.core.Koin

/**
 * 建立開團詳情的 Store
 *
 * @param campaignId 開團的識別碼
 * @param isShowingUnpaidOnly 分貨清單一開始是否只顯示還沒全部收款的客戶
 * @return 已經開始讀取帳本的新 Store
 */
internal fun Koin.buildCampaignDetailStore(
    campaignId: String,
    isShowingUnpaidOnly: Boolean,
): Store<CampaignDetailState, CampaignDetailIntent, CampaignDetailOutput> =
    makeCampaignDetailStore(
        runtime = get(),
        campaignId = campaignId,
        isShowingUnpaidOnly = isShowingUnpaidOnly,
        edits = get(),
        orderEdits = get(),
        orders = get<LedgerQueries>().orders,
        campaigns = get<LedgerQueries>().campaigns,
        reminderLinks = get<LedgerQueries>().reminderLinks,
        scheduler = get(),
        reminderQueue = get(),
        clock = get(),
        nameCollator = get(),
    )
