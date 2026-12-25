//
//  RootNavigationLayout.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/27.
//

import LeoKit
import SwiftUI

/// App 的原生自適應根分頁與目的地宿主
struct RootNavigationLayout: View {

    // MARK: - Properties

    /// 側邊欄品牌標誌的圓角，隨動態字級等比放大
    @ScaledMetric private var logoTileCornerRadius: CGFloat = LKRadius.radius6

    /// 側邊欄品牌標誌的邊長，隨動態字級等比放大
    @ScaledMetric private var logoTileSize: CGFloat = LKSize.iconXl

    /// 持有目前分頁與各分頁 Coordinator 的根 Coordinator
    @Environment(AppCoordinator.self) private var coordinator

    /// App 目前選用的顯示語系
    let language: AppLanguage

    // MARK: - Body

    /// 以同一組五個目的地呈現原生可調整分頁列與側邊欄
    var body: some View {
        TabView(selection: selectedTab) {
            Tab(
                RootTab.dashboard.title,
                systemImage: RootTab.dashboard.systemImage,
                value: RootTab.dashboard
            ) {
                destination(for: .dashboard)
            }
            .accessibilityIdentifier(BLAccessibilityID.Root.tab(.dashboard))

            Tab(
                RootTab.orders.title,
                systemImage: RootTab.orders.systemImage,
                value: RootTab.orders
            ) {
                destination(for: .orders)
            }
            .badge(coordinator.dashboard.activeOrderCount)
            .accessibilityIdentifier(BLAccessibilityID.Root.tab(.orders))

            Tab(
                RootTab.campaigns.title,
                systemImage: RootTab.campaigns.systemImage,
                value: RootTab.campaigns
            ) {
                destination(for: .campaigns)
            }
            .accessibilityIdentifier(BLAccessibilityID.Root.tab(.campaigns))

            Tab(
                RootTab.insights.title,
                systemImage: RootTab.insights.systemImage,
                value: RootTab.insights
            ) {
                destination(for: .insights)
            }
            .accessibilityIdentifier(BLAccessibilityID.Root.tab(.insights))

            Tab(RootTab.more.title, systemImage: RootTab.more.systemImage, value: RootTab.more) {
                destination(for: .more)
            }
            .accessibilityIdentifier(BLAccessibilityID.Root.tab(.more))
        }
        .tabViewStyle(.sidebarAdaptable)
        .defaultAdaptableTabBarPlacement(.tabBar)
        .tabViewSidebarHeader {
            sidebarHeader
        }
        // 在其他分頁時總覽的畫面不會訂閱，訂單分頁的徽章仍要更新
        .task(id: coordinator.dashboard.root?.id) {
            await coordinator.dashboard.observe()
        }
    }
}

// MARK: - Private Views

private extension RootNavigationLayout {

    /// 依根分頁回傳其專屬功能畫面，並交給它自己的 Coordinator
    ///
    /// 資料可以使用、共用 Store 建立之後才有內容，訂單與開團由各自的畫面判斷
    ///
    /// - Parameter tab: 要呈現的根分頁
    /// - Returns: 分頁的畫面
    @ViewBuilder
    func destination(for tab: RootTab) -> some View {
        switch tab {
        case .dashboard:
            if let handle = coordinator.dashboard.root {
                SharedStoreContainerView(handle: handle) { output in
                    coordinator.dashboard.receive(output)
                } content: { host, send in
                    DashboardView(viewState: host.viewState, send: send, language: language)
                }
            }

        case .orders:
            OrdersView(language: language)
                .environment(coordinator.orders)

        case .campaigns:
            CampaignView(language: language)
                .environment(coordinator.campaigns)

        case .insights:
            if let handle = coordinator.insights.root {
                SharedStoreContainerView(handle: handle) { output in
                    coordinator.insights.receive(output)
                } content: { host, send in
                    InsightsView(viewState: host.viewState, send: send, language: language)
                }
            }

        case .more:
            MoreView(language: language)
                .environment(coordinator.more)
        }
    }

    /// BL 品牌色標誌與 App 名稱，僅顯示於原生根側邊欄
    var sidebarHeader: some View {
        HStack(spacing: LKSpacing.spacing8) {
            ZStack {
                RoundedRectangle(cornerRadius: logoTileCornerRadius, style: .continuous)
                    .frame(width: logoTileSize, height: logoTileSize)
                    .foregroundStyle(LKColor.brand)

                Text(verbatim: "BL")
                    .font(LKFont.caption.weight(.bold))
                    .foregroundStyle(LKColor.textOnBrand)
            }

            Text(verbatim: "BuyLedger")
                .font(LKFont.headline.weight(.bold))
                .foregroundStyle(LKColor.textPrimary)

            Spacer(minLength: LKSpacing.spacing0)
        }
        .padding(.vertical, LKSpacing.spacing2)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(BLAccessibilityID.Root.sidebar)
    }
}

// MARK: - Private Method

private extension RootNavigationLayout {

    /// 目前分頁的綁定，切換都經過根 Coordinator
    var selectedTab: Binding<RootTab> {
        Binding {
            coordinator.selectedTab
        } set: { tab in
            coordinator.select(tab)
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("自適應根導覽") {
    @Previewable @State var coordinator = AppCoordinator.previewValue

    RootNavigationLayout(language: .traditionalChinese)
        .environment(coordinator)
        .onAppear {
            coordinator.dataAvailabilityChanged()
        }
}

#endif
