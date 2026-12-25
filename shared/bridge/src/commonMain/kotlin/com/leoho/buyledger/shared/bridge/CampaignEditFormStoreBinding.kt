package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.campaigns.CampaignEditFormIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignEditFormOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignEditFormState
import com.leoho.buyledger.shared.presentation.campaigns.makeCampaignEditFormStore
import org.koin.core.Koin

/**
 * 建立開團表單的 Store
 *
 * @param campaignId 要編輯的開團識別碼；新增時為 `null`
 * @return 已經開始讀取帳本的新 Store
 */
internal fun Koin.buildCampaignEditFormStore(
    campaignId: String?,
): Store<CampaignEditFormState, CampaignEditFormIntent, CampaignEditFormOutput> =
    makeCampaignEditFormStore(
        runtime = get(),
        campaignId = campaignId,
        edits = get(),
        reminderLinks = get<LedgerQueries>().reminderLinks,
        clock = get(),
        calendarSource = get(),
        idGenerator = get(),
    )
