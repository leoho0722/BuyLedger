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
 * @return 已經開始讀取帳本的新 Store
 */
internal fun Koin.buildCampaignListStore(): Store<CampaignListState, CampaignListIntent, CampaignListOutput> =
    makeCampaignListStore(
        runtime = get(),
        edits = get(),
        orders = get<LedgerQueries>().orders,
        campaigns = get<LedgerQueries>().campaigns,
        reminderLinks = get<LedgerQueries>().reminderLinks,
        scheduler = get(),
        settingsOpener = get(),
        schedule = get(),
        environmentEvents = get(),
        clock = get(),
        calendarSource = get(),
        nameCollator = get(),
    )
