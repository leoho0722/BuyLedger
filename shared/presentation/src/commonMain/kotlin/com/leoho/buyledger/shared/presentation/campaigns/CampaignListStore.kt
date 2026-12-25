package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventBus
import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.capabilities.SystemSettingsOpener
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime
import kotlin.time.Clock

/**
 * 建立開團清單的 Store 並立刻開始讀取，不等畫面出現；在主執行緒呼叫
 *
 * 帳本可以使用時就建立，並比開團的詳情與表單存在得久：自動收單與提醒由它執行
 *
 * @param runtime 所有 Store 共用的執行環境
 * @param edits 開團與提醒的寫入
 * @param orders 全部訂單的查詢
 * @param campaigns 全部開團的查詢
 * @param reminderLinks 提醒的查詢
 * @param scheduler 系統行事曆
 * @param settingsOpener 開啟系統設定
 * @param schedule 自動停止收單的評估紀錄，App 共用
 * @param environmentEvents App 共用的環境事件
 * @param clock 現在時間的來源
 * @param calendarSource 裝置曆法設定的來源
 * @param nameCollator 名稱的排序規則
 * @return 已經開始讀取的新 Store，用完要呼叫 [Store.close]
 */
public fun makeCampaignListStore(
    runtime: StoreRuntime,
    edits: CampaignEdits,
    orders: LedgerQuerySource<List<LedgerOrder>>,
    campaigns: LedgerQuerySource<List<Campaign>>,
    reminderLinks: LedgerQuerySource<Map<String, CampaignReminderLink>>,
    scheduler: CalendarReminderScheduler,
    settingsOpener: SystemSettingsOpener,
    schedule: CampaignAutoCloseSchedule,
    environmentEvents: AppEnvironmentEventBus,
    clock: Clock,
    calendarSource: LedgerCalendarSource,
    nameCollator: NameCollator,
): Store<CampaignListState, CampaignListIntent, CampaignListOutput> {
    val reducer = CampaignListReducer(
        edits = edits,
        orders = orders,
        campaigns = campaigns,
        reminderLinks = reminderLinks,
        scheduler = scheduler,
        settingsOpener = settingsOpener,
        schedule = schedule,
        environmentEvents = environmentEvents,
        clock = clock,
        calendarSource = calendarSource,
        nameCollator = nameCollator,
    )
    return Store(reducer, runtime).also { it.send(ListStarted) }
}
