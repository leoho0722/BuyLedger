//
//  DashboardView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 總覽分頁的主要畫面
struct DashboardView: View {

    // MARK: - Properties

    /// 目前的動態字級；用來讓載入骨架的 KPI 格欄數與實際畫面一致
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 骨架中摘要卡的高度，隨字級縮放
    @ScaledMetric private var heroPlaceholderHeight: CGFloat = 180

    /// 骨架中每張 KPI 卡的高度，隨字級縮放
    @ScaledMetric private var kpiPlaceholderHeight: CGFloat = 88

    /// 骨架中清單卡的高度，隨字級縮放
    @ScaledMetric private var listPlaceholderHeight: CGFloat = 240

    /// onboarding 圖示底圓的直徑，與圖示同樣以 `.largeTitle` 為基準縮放
    @ScaledMetric(relativeTo: .largeTitle) private var onboardingCircleSize: CGFloat = 132

    /// onboarding 圖示尺寸，隨字級縮放 (以 `.largeTitle` 為基準)
    @ScaledMetric(relativeTo: .largeTitle) private var onboardingIconSize: CGFloat = 56

    /// 畫面顯示的值
    let viewState: DashboardViewState

    /// 把使用者的操作交給總覽頁的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.dashboard.DashboardIntent) -> Void

    /// App 目前選用的顯示語系
    let language: AppLanguage

    // MARK: - Body

    /// 總覽頁骨架，導覽堆疊內依畫面狀態切換內容，進入畫面時通知共用 Store
    var body: some View {
        // 導覽列由 `NavigationStack` 建立，測試以畫面根容器判定就緒
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.blBackground)
                .rootNavigationTitle("dashboard.overview.title.overview", language: language)
        }
        .task {
            // 掛在穩定堆疊上且只送出，避免分支互換重跑或離開畫面時取消讀取
            send(SharedPresentation.dashboard.DashboardIntent.ScreenAppeared.shared)
        }
    }
}

// MARK: - Private Views

private extension DashboardView {

    /// 依畫面狀態切換的主體
    ///
    /// - Note: 狀態來源是 `DashboardViewState.screenState`，這裡只讀一次
    /// - Note: 根 identifier 掛在各分支自己的容器上，不掛最外層 `Group`
    var content: some View {
        Group {
            switch viewState.screenState {
            case .loading:
                loadingPlaceholder

            case .failed(let message):
                BLLoadFailureView(
                    message: message,
                    onRetry: {
                        send(SharedPresentation.dashboard.DashboardIntent.RetryRequested.shared)
                    },
                    retryIdentifier: BLAccessibilityID.Dashboard.loadFailureRetryButton
                )
                .accessibilityIdentifier(BLAccessibilityID.Dashboard.loadFailure)

            case .onboarding:
                scrollContainer {
                    onboardingHero
                }
                .accessibilityIdentifier(BLAccessibilityID.Dashboard.root)

            case .overview(let overview):
                scrollContainer {
                    sections(overview: overview)
                }
                .blReadableScrollContent(.text)
                .accessibilityIdentifier(BLAccessibilityID.Dashboard.root)
            }
        }
    }

    /// 首次載入訂單前顯示的骨架
    var loadingPlaceholder: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BLSpacing.large) {
                RoundedRectangle(cornerRadius: BLRadius.large, style: .continuous)
                    .frame(height: heroPlaceholderHeight)
                    .foregroundStyle(.blFillTertiary)

                LazyVGrid(
                    columns: DashboardKPITiles.columns(for: dynamicTypeSize),
                    spacing: BLSpacing.small
                ) {
                    ForEach(0..<4, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: BLRadius.large, style: .continuous)
                            .frame(height: kpiPlaceholderHeight)
                            .foregroundStyle(.blFillQuaternary)
                    }
                }

                RoundedRectangle(cornerRadius: BLRadius.large, style: .continuous)
                    .frame(height: listPlaceholderHeight)
                    .foregroundStyle(.blFillQuaternary)
            }
            .padding(.horizontal, BLSpacing.large)
            .padding(.vertical, BLSpacing.large)
        }
        .blReadableScrollContent(.text)
        .overlay {
            BLDelayedProgressView()
        }
        .scrollDisabled(true)
        .accessibilityElement()
        .accessibilityLabel(Text("common.action.label.loading"))
        .accessibilityIdentifier(BLAccessibilityID.Dashboard.loading)
    }

    /// 組出首頁 onboarding 與總覽共用的捲動容器
    ///
    /// - Parameter content: 捲動容器內的內容
    /// - Returns: 首頁內容捲動容器
    func scrollContainer<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ScrollView {
            content()
                .padding(.horizontal, BLSpacing.large)
                .padding(.vertical, BLSpacing.large)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// 第一次開 App 還沒有任何訂單時的引導畫面
    var onboardingHero: some View {
        VStack(spacing: BLSpacing.large) {
            ZStack {
                Circle()
                    .frame(width: onboardingCircleSize, height: onboardingCircleSize)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.blAccent, .blIndigo],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                Image(systemName: "shippingbox.fill")
                    .font(.system(size: onboardingIconSize, weight: .semibold))
                    .foregroundStyle(.white)
            }
            // 純裝飾插圖：訊息由下方文字承載，朗讀符號名稱只是雜訊
            .accessibilityHidden(true)

            VStack(spacing: BLSpacing.small) {
                Text("dashboard.overview.label.welcomeBuyledger")
                    .blTextStyle(.title1)
                    .foregroundStyle(.blLabel)

                Text("dashboard.overview.message.thereOrdersYet")
                    .multilineTextAlignment(.center)
                    .blTextStyle(.subhead)
                    .foregroundStyle(.blSecondaryLabel)
            }
            .padding(.horizontal, BLSpacing.large)

            Button {
                send(SharedPresentation.dashboard.DashboardIntent.NewOrderTapped.shared)
            } label: {
                Label("dashboard.overview.label.createFirstOrder", systemImage: "plus")
            }
            .buttonStyle(BLButtonStyle(variant: .primary))
            .accessibilityIdentifier(BLAccessibilityID.Dashboard.emptyStateActionButton)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, BLSpacing.section * 2)
        // 保留子元素 identifier，讓測試可點擊行動按鈕
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(BLAccessibilityID.Dashboard.emptyState)
    }

    /// 組出有訂單時的各區段，由上而下是日期子標、本月摘要、進行中的開團與近期訂單
    ///
    /// - Parameter overview: 以同一個時間計算的統計
    /// - Returns: 各區段 view
    func sections(overview: DashboardOverview) -> some View {
        VStack(alignment: .leading, spacing: BLSpacing.large) {
            titleHeader(overview: overview)

            DashboardSummarySection(overview: overview)

            DashboardOngoingCampaignsSection(campaigns: overview.ongoingCampaigns, send: send)

            DashboardRecentOrdersSection(recentOrders: overview.recentOrders, send: send)
        }
    }

    /// 組出大標題上方的日期子標，和下方的統計使用同一個時間與時區
    ///
    /// - Parameter overview: 以同一個時間計算的統計
    /// - Returns: 日期子標 view
    func titleHeader(overview: DashboardOverview) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(overview.dateText(locale: locale))
                .font(BLTypographyStyle.footnote.font.weight(.medium))
                .foregroundStyle(.blSecondaryLabel)
                .accessibilityIdentifier(BLAccessibilityID.Dashboard.currentDateSubtitle)
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("dashboard.overview.title.overview") {
    DashboardView(viewState: .sample, send: { _ in }, language: .traditionalChinese)
}

#endif

#Preview("common.action.label.loading") {
    DashboardView(
        viewState: DashboardViewState(content: .loading),
        send: { _ in },
        language: .traditionalChinese
    )
}

#Preview("載入失敗") {
    DashboardView(
        viewState: DashboardViewState(content: .failed),
        send: { _ in },
        language: .traditionalChinese
    )
}

#Preview("首次使用") {
    DashboardView(
        viewState: DashboardViewState(content: .onboarding),
        send: { _ in },
        language: .traditionalChinese
    )
}
