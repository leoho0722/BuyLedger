package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.insights.InsightsIntent
import com.leoho.buyledger.shared.presentation.insights.InsightsOutput
import com.leoho.buyledger.shared.presentation.insights.InsightsState
import com.leoho.buyledger.shared.presentation.insights.makeInsightsStore
import org.koin.core.Koin

/**
 * 建立分析的 Store
 *
 * @return 已經開始讀取訂單與開團的新 Store
 */
internal fun Koin.buildInsightsStore(): Store<InsightsState, InsightsIntent, InsightsOutput> {
    val queries = get<LedgerQueries>()
    return makeInsightsStore(
        runtime = get(),
        orders = queries.orders,
        campaigns = queries.campaigns,
        environmentEvents = get(),
        clock = get(),
        calendarSource = get(),
        nameCollator = get(),
    )
}
