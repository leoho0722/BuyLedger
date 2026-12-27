package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.IdGenerator
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime
import kotlin.time.Clock

/**
 * 建立開團表單的 Store；編輯時立刻開始讀取開團，在主執行緒呼叫
 *
 * @param runtime 所有 Store 共用的執行環境
 * @param windowId 表單所屬的視窗，行事曆提醒的結果由同一個視窗的清單告知
 * @param campaignId 要編輯的開團；新增時為 `null`
 * @param edits 開團的寫入
 * @param reminderLinks 提醒的查詢
 * @param reminderQueue 行事曆提醒，App 共用
 * @param clock 現在時間的來源
 * @param calendarSource 裝置曆法設定的來源
 * @param idGenerator 新開團的識別碼
 * @return 新的 Store，用完要呼叫 [Store.close]
 */
public fun makeCampaignEditFormStore(
    runtime: StoreRuntime,
    windowId: String,
    campaignId: String?,
    edits: CampaignEdits,
    reminderLinks: LedgerQuerySource<Map<String, CampaignReminderLink>>,
    reminderQueue: CampaignReminderQueue,
    clock: Clock,
    calendarSource: LedgerCalendarSource,
    idGenerator: IdGenerator,
): Store<CampaignEditFormState, CampaignEditFormIntent, CampaignEditFormOutput> {
    val reducer = CampaignEditFormReducer(
        windowId = windowId,
        campaignId = campaignId,
        edits = edits,
        reminderLinks = reminderLinks,
        reminderQueue = reminderQueue,
        clock = clock,
        calendarSource = calendarSource,
        idGenerator = idGenerator,
    )
    return Store(reducer, runtime).also { it.send(FormStarted) }
}
