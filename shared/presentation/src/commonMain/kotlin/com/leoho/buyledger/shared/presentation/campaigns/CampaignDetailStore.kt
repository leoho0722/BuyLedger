package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime
import kotlin.time.Clock

/**
 * 建立一個開團詳情的 Store 並立刻開始讀取；在主執行緒呼叫
 *
 * @param runtime 所有 Store 共用的執行環境
 * @param campaignId 要顯示的開團
 * @param isShowingUnpaidOnly 是否只顯示未收款，用上一次 [CampaignDetailOutput.UnpaidOnlyChanged] 的值
 * @param edits 開團的寫入
 * @param orderEdits 訂單收款狀態的寫入
 * @param orders 全部訂單的查詢
 * @param campaigns 全部開團的查詢
 * @param reminderLinks 提醒的查詢
 * @param scheduler 系統行事曆
 * @param reminderQueue 行事曆提醒的排隊，App 共用
 * @param clock 結團日期的來源
 * @param nameCollator 名稱的排序規則
 * @return 已經開始讀取的新 Store，用完要呼叫 [Store.close]
 */
public fun makeCampaignDetailStore(
    runtime: StoreRuntime,
    campaignId: String,
    isShowingUnpaidOnly: Boolean,
    edits: CampaignEdits,
    orderEdits: OrderEdits,
    orders: LedgerQuerySource<List<LedgerOrder>>,
    campaigns: LedgerQuerySource<List<Campaign>>,
    reminderLinks: LedgerQuerySource<Map<String, CampaignReminderLink>>,
    scheduler: CalendarReminderScheduler,
    reminderQueue: CampaignReminderQueue,
    clock: Clock,
    nameCollator: NameCollator,
): Store<CampaignDetailState, CampaignDetailIntent, CampaignDetailOutput> {
    val reducer = CampaignDetailReducer(
        campaignId = campaignId,
        isShowingUnpaidOnly = isShowingUnpaidOnly,
        edits = edits,
        orderEdits = orderEdits,
        orders = orders,
        campaigns = campaigns,
        reminderLinks = reminderLinks,
        scheduler = scheduler,
        reminderQueue = reminderQueue,
        clock = clock,
        nameCollator = nameCollator,
    )
    return Store(reducer, runtime).also { it.send(DetailStarted) }
}
