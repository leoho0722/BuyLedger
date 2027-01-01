//
//  DashboardKPIGrid.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/31.
//

import LeoKit
import SwiftUI

/// KPI 卡的格狀排列，總覽與載入中的骨架共用；無障礙字級改為單欄
struct DashboardKPIGrid<Content: View>: View {

    // MARK: - Properties

    /// 目前的動態字級
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 依序排進格子的內容
    @ViewBuilder let content: Content

    // MARK: - Body

    /// 依動態字級決定欄數的格狀排列
    var body: some View {
        LazyVGrid(columns: columns, spacing: LKSpacing.spacing8) {
            content
        }
    }
}

// MARK: - Private Method

private extension DashboardKPIGrid {

    /// 格狀排列的欄位設定
    var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        return Array(repeating: GridItem(.flexible(), spacing: LKSpacing.spacing8), count: count)
    }
}

// MARK: - Preview

#if DEBUG

#Preview("KPI 卡的骨架") {
    DashboardKPIGrid {
        ForEach(0..<4, id: \.self) { _ in
            LKShape.lg
                .frame(height: 80)
                .foregroundStyle(LKColor.bgSubtle)
        }
    }
    .padding()
}

#endif
