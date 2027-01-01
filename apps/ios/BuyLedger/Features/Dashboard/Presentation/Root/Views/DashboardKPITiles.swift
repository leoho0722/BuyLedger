//
//  DashboardKPITiles.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/5.
//

import LeoKit
import SwiftUI

/// 總覽的 KPI 卡區段：營業額、成本、毛利率與進行中訂單
struct DashboardKPITiles: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 進行中的訂單筆數，不限本月
    let activeOrderCount: Int

    /// 本月的金額與和上月的比較
    let month: DashboardMonth

    // MARK: - Body

    /// 格狀排列的 4 張 KPI 卡
    var body: some View {
        DashboardKPIGrid {
            revenueTile

            costTile

            grossMarginTile

            activeOrdersTile
        }
    }
}

// MARK: - Private Views

private extension DashboardKPITiles {

    /// 營業額與相對上月的變化率
    var revenueTile: some View {
        DashboardKPITile(
            delta: MonthOverMonthFormatStyle(.signedPercent, locale: locale)
                .format(month.revenueChange),
            kpi: .revenue,
            label: "dashboard.overview.label.revenue",
            tint: .blAccent,
            trend: BLTrend(delta: month.revenueChange),
            value: OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(month.revenue)
        )
    }

    /// 成本與相對上月的變化率
    var costTile: some View {
        DashboardKPITile(
            delta: MonthOverMonthFormatStyle(.signedPercent, locale: locale)
                .format(month.costChange),
            kpi: .cost,
            label: "orders.detail.label.cost",
            tint: .blOrange,
            trend: BLTrend(delta: month.costChange),
            value: OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(month.cost)
        )
    }

    /// 毛利率與相對上月的百分點差
    var grossMarginTile: some View {
        DashboardKPITile(
            delta: MonthOverMonthFormatStyle(.signedPoints, locale: locale)
                .format(month.marginChange),
            kpi: .grossMargin,
            label: "orders.detail.label.grossMargin",
            tint: .blGreen,
            trend: BLTrend(delta: month.marginChange),
            value: OptionalPlaceholderFormatStyle(
                .percent.precision(.fractionLength(1)).locale(locale)
            )
            .format(month.margin)
        )
    }

    /// 進行中訂單數，沒有上月比較值，變化指標改顯示件數；兩處的筆數都不加千分位
    var activeOrdersTile: some View {
        DashboardKPITile(
            delta: AppLanguage(locale: locale).resolve(activeOrderNote),
            kpi: .activeOrders,
            label: "dashboard.overview.label.activeOrders",
            tint: .blPurple,
            trend: .unavailable,
            value: String(activeOrderCount)
        )
    }
}

// MARK: - Computed Properties

extension DashboardKPITiles {

    /// 進行中訂單下方的件數說明「N 件進行中」；筆數不是金額，以字串帶入才不會加上千分位
    var activeOrderNote: LocalizedStringResource {
        LocalizedStringResource(
            "dashboard.overview.label.activeCountInProgress",
            defaultValue: "\(String(activeOrderCount))"
        )
    }
}

// MARK: - Preview

#if DEBUG

#Preview("KPI 卡格狀") {
    DashboardKPITiles(
        activeOrderCount: DashboardOverview.sample.activeOrderCount,
        month: DashboardOverview.sample.month
    )
    .padding()
}

#endif
