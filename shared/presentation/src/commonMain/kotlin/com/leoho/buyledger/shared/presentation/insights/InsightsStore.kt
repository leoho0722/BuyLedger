package com.leoho.buyledger.shared.presentation.insights

import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventBus
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime
import kotlin.time.Clock

/**
 * 建立分析頁的 Store 並立刻開始讀取帳本，不等畫面出現；在主執行緒呼叫
 *
 * @param runtime 所有 Store 共用的執行環境
 * @param orders 全部訂單的查詢
 * @param campaigns 全部開團的查詢
 * @param environmentEvents App 共用的環境事件，收到時重新計算
 * @param clock 現在時間的來源，每次計算時讀取
 * @param calendarSource 裝置曆法設定的來源，每次計算時讀取
 * @param nameCollator 名稱的排序規則
 * @return 已經開始讀取的新 Store，用完要呼叫 [Store.close]
 */
public fun makeInsightsStore(
    runtime: StoreRuntime,
    orders: LedgerQuerySource<List<LedgerOrder>>,
    campaigns: LedgerQuerySource<List<Campaign>>,
    environmentEvents: AppEnvironmentEventBus,
    clock: Clock,
    calendarSource: LedgerCalendarSource,
    nameCollator: NameCollator,
): Store<InsightsState, InsightsIntent, InsightsOutput> {
    val reducer = InsightsReducer(
        orders = orders,
        campaigns = campaigns,
        environmentEvents = environmentEvents,
        clock = clock,
        calendarSource = calendarSource,
        nameCollator = nameCollator,
    )
    return Store(reducer, runtime).also { it.send(Started) }
}
