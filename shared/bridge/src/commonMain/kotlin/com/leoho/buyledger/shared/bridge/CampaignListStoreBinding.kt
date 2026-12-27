package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListState
import com.leoho.buyledger.shared.presentation.campaigns.makeCampaignListStore
import org.koin.core.Koin

/**
 * 建立開團清單的 Store
 *
 * @param windowId 清單所屬的視窗
 * @return 已經開始讀取帳本的新 Store
 */
internal fun Koin.buildCampaignListStore(
    windowId: String,
): Store<CampaignListState, CampaignListIntent, CampaignListOutput> =
    makeCampaignListStore(
        runtime = get(),
        windowId = windowId,
        edits = get(),
        orders = get<LedgerQueries>().orders,
        campaigns = get<LedgerQueries>().campaigns,
        settingsOpener = get(),
        schedule = get(),
        reminderQueue = get(),
        environmentEvents = get(),
        clock = get(),
        calendarSource = get(),
        nameCollator = get(),
    )
