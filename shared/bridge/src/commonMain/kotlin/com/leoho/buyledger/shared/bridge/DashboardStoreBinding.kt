package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.dashboard.DashboardIntent
import com.leoho.buyledger.shared.presentation.dashboard.DashboardOutput
import com.leoho.buyledger.shared.presentation.dashboard.DashboardState
import com.leoho.buyledger.shared.presentation.dashboard.makeDashboardStore
import org.koin.core.Koin

/**
 * 建立總覽的 Store
 *
 * @return 已經開始讀取訂單與開團的新 Store
 */
internal fun Koin.buildDashboardStore(): Store<DashboardState, DashboardIntent, DashboardOutput> {
    val queries = get<LedgerQueries>()
    return makeDashboardStore(
        runtime = get(),
        orders = queries.orders,
        campaigns = queries.campaigns,
        preferences = get(),
        environmentEvents = get(),
        clock = get(),
        calendarSource = get(),
        nameCollator = get(),
    )
}
