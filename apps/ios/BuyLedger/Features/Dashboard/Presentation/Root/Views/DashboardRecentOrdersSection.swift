//
//  DashboardRecentOrdersSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/5.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 總覽的「近期訂單」區段：標題列與「查看全部」，下方是訂單卡，沒有訂單時顯示空狀態
struct DashboardRecentOrdersSection: View {

    // MARK: - Properties

    /// 目前的動態字級；用來在無障礙字級下把標題列改為上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 近期訂單，依日期由新到舊，已由共用模組取好顯示筆數
    let recentOrders: [DashboardRecentOrder]

    /// 把使用者的操作交給總覽頁的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.dashboard.DashboardIntent) -> Void

    // MARK: - Body

    /// 區段骨架，標題列下方依有無訂單顯示訂單卡或空狀態
    var body: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
            header

            if recentOrders.isEmpty {
                emptyState
            } else {
                orderList
            }
        }
    }
}

// MARK: - Private Views

private extension DashboardRecentOrdersSection {

    /// 區段標題與「查看全部」按鈕
    var header: some View {
        headerLayout {
            Text("dashboard.overview.label.recentOrders")
                .font(LKFont.title3.weight(.bold))
                .foregroundStyle(LKColor.textPrimary)

            if !dynamicTypeSize.isAccessibilitySize {
                Spacer()
            }

            Button("dashboard.overview.label.viewAll") {
                send(SharedPresentation.dashboard.DashboardIntent.AllOrdersTapped.shared)
            }
            .buttonStyle(.lk(.plain))
            .accessibilityIdentifier(BLAccessibilityID.Dashboard.recentOrdersSeeAllButton)
        }
    }

    /// 沒有任何訂單時的空狀態
    var emptyState: some View {
        LKEmptyState(
            AppLanguage.resolve("dashboard.overview.label.noOrders", locale: locale),
            systemImage: "tray",
            message: AppLanguage.resolve(
                "dashboard.overview.message.createFirstOrder",
                locale: locale
            )
        )
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, LKSpacing.spacing16)
        .background(LKColor.bgCanvas)
    }

    /// 裝著近期訂單列的卡片，列與列之間以分隔線隔開
    var orderList: some View {
        LKCard(flush: true) {
            VStack(spacing: LKSpacing.spacing0) {
                ForEach(Array(recentOrders.enumerated()), id: \.element.id) { index, order in
                    OrderRowView(content: order.rowContent)
                        .padding(.horizontal, LKSpacing.spacing16)
                        .padding(.vertical, LKSpacing.spacing4)
                        .accessibilityIdentifier(
                            BLAccessibilityID.Dashboard.recentOrderRow(orderID: order.id)
                        )

                    if index < recentOrders.count - 1 {
                        // 分隔線對齊訂單列的文字起點，縮排跟著訂單列的版面
                        Divider()
                            .padding(.leading, OrderRowView.dividerInset)
                    }
                }
            }
        }
    }
}

// MARK: - Private Method

private extension DashboardRecentOrdersSection {

    /// 標題與「查看全部」的排列：一般字級左右並排，輔助使用的字級上下排列
    var headerLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
    }
}

// MARK: - Preview

#if DEBUG

#Preview("dashboard.overview.label.recentOrders") {
    DashboardRecentOrdersSection(
        recentOrders: DashboardOverview.sample.recentOrders,
        send: { _ in }
    )
    .padding()
}

#endif

#Preview("沒有訂單") {
    DashboardRecentOrdersSection(recentOrders: [], send: { _ in })
        .padding()
}
