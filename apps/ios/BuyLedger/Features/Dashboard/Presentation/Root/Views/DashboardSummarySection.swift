//
//  DashboardSummarySection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/5.
//

import LeoKit
import SwiftUI

/// 總覽的本月摘要區段，固定依序呈現 hero 卡與完整 KPI 格
struct DashboardSummarySection: View {

    // MARK: - Properties

    /// 本月金額、月目標與走勢的來源
    let overview: DashboardOverview

    // MARK: - Body

    /// 先顯示本月摘要，再依動態字級排列四項 KPI
    var body: some View {
        VStack(spacing: LKSpacing.spacing12) {
            DashboardHeroCard(overview: overview)

            DashboardKPITiles(
                activeOrderCount: overview.activeOrderCount,
                month: overview.month
            )
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("本月摘要") {
    DashboardSummarySection(overview: .sample)
        .padding()
}

#endif
