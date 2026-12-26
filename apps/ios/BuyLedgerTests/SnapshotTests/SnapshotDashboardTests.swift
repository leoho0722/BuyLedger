//
//  SnapshotDashboardTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/5.
//

import Foundation
import LeoKit
import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// `DashboardView` 的快照測試，涵蓋各尺寸分類與資料狀態
@MainActor
struct SnapshotDashboardTests {

    // spectra-scenario: control-interaction-feedback / Disabled button is visually distinct
    /// 驗證儀表板有訂單時顯示統計畫面，畫面符合基準圖
    ///
    /// - Note: 水平 `.compact`、垂直 `.regular` 模擬 iPhone 直向，不依賴 snapshot host 的尺寸分類
    /// - Note: 以固定的值建立畫面，不建立共用 Store，畫面本身不讀取時間
    @Test
    func dashboardView_一般儀表板資料_符合基準圖() {
        // Given
        let viewState = makeOverviewState()

        // When
        let view = DashboardView(
            viewState: viewState,
            send: { _ in },
            language: .traditionalChinese
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.horizontalSizeClass, .compact)
            .environment(\.verticalSizeClass, .regular)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證儀表板在最大輔助字級時，hero 卡的目標進度改為垂直堆疊排列，進度文字不截斷數字，畫面符合基準圖
    ///
    /// - Note: 水平 `.compact`、垂直 `.regular` 模擬 iPhone 直向
    /// - Note: 輔助字級下 hero 卡進度條與文字垂直堆疊，文字不截斷數字
    @Test
    func dashboardView_最大輔助字級_目標進度堆疊排列() {
        // Given
        let viewState = makeOverviewState()

        // When
        let view = DashboardView(
            viewState: viewState,
            send: { _ in },
            language: .traditionalChinese
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.horizontalSizeClass, .compact)
            .environment(\.verticalSizeClass, .regular)
            .environment(\.dynamicTypeSize, .accessibility5)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證儀表板帶進行中的開團時，在 KPI 與近期訂單之間顯示「進行中的開團」區段，畫面符合基準圖
    ///
    /// - Note: 區段位於 393 × 852 畫面內，不需加高
    /// - Note: 水平 `.compact`、垂直 `.regular` 模擬 iPhone 直向，不依賴 snapshot host 的尺寸分類
    /// - Note: 以固定的值建立畫面，不建立共用 Store，畫面本身不讀取時間
    @Test
    func dashboardView_含進行中開團_顯示進行中的開團區段() {
        // Given
        let viewState = makeOverviewState(ongoingCampaigns: [makeOngoingCampaign()])

        // When
        let view = DashboardView(
            viewState: viewState,
            send: { _ in },
            language: .traditionalChinese
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.horizontalSizeClass, .compact)
            .environment(\.verticalSizeClass, .regular)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    // spectra-scenario: dynamic-type-adaptation / Net profit figure stays on one line
    // spectra-scenario: dynamic-type-adaptation / Key metric values stay on one line
    // spectra-scenario: dynamic-type-adaptation / Text that is not an amount keeps wrapping
    /// 驗證深色外觀與最大字級時，摘要、開團與近期訂單的文字都看得到，畫面符合基準圖
    ///
    /// - Note: 帶進行中的開團，讓每個區段都入鏡
    /// - Note: 最大字級的內容改為上下排列，加高畫面露出整個總覽
    /// - Note: 最大字級的淨利與指標金額都比卡片寬，看得出縮小後仍是完整的一行
    /// - Note: 最大字級的開團名稱與「筆數 · 金額」都放不進一行，看得出是換行而不是縮小或截斷
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    // spectra-scenario: order-row-summary / A row in a list that is not grouped by day
    @Test("深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func dashboardView_不同外觀與字級_文字都看得到(variant: AppearanceVariant) {
        // Given
        let viewState = variant == .largestText
            ? makeOverviewState(
                month: makeLargeAmountMonth(),
                goal: DashboardGoal(amount: 8_000_000, progress: 0, percent: 0),
                ongoingCampaigns: [makeLargeAmountCampaign()]
            )
            : makeOverviewState(ongoingCampaigns: [makeOngoingCampaign()])

        // When
        let view = DashboardView(
            viewState: viewState,
            send: { _ in },
            language: .traditionalChinese
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.horizontalSizeClass, .compact)
            .environment(\.verticalSizeClass, .regular)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.height)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: variant.interfaceStyle)),
            named: variant.rawValue
        )
    }

    /// 驗證一般字級的最大一級、名稱與摘要放不進同一行時，名稱換行，摘要保持完整的一行，符合基準圖
    @Test
    func dashboardOngoingCampaignsSection_一般字級最大一級_名稱換行而不截斷() {
        // Given
        let campaigns = [makeLargeAmountCampaign()]

        // When
        let view = DashboardOngoingCampaignsSection(campaigns: campaigns, send: { _ in })
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.dynamicTypeSize, .xxxLarge)
            .padding(LKSpacing.spacing16)
            .frame(width: 393)
            .fixedSize(horizontal: false, vertical: true)
            .background(LKColor.bgCanvas)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證寬版 (iPad 的 `regular` 寬度) 儀表板的摘要在上、含成本的四項 KPI 兩欄在下，內容限寬置中，畫面符合基準圖
    ///
    /// - Note: 統計與一般儀表板資料相同且不帶開團
    /// - Note: 使用離屏快照，避免 key window 尺寸造成不穩定
    @Test
    func dashboardView_寬版_摘要在上四項KPI兩欄() {
        // Given
        let viewState = makeOverviewState()

        // When
        let view = DashboardView(
            viewState: viewState,
            send: { _ in },
            language: .traditionalChinese
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.horizontalSizeClass, .regular)
            .environment(\.verticalSizeClass, .regular)
            .frame(width: 1024, height: 768)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證大尺寸 iPhone 橫向 (水平 `regular`、垂直 `compact`，956 × 440) 的儀表板，KPI 卡維持在 hero 卡下方，畫面符合基準圖
    ///
    /// - Note: 所有寬度都依同一順序垂直排列，寬度超過閱讀上限時內容置中
    /// - Note: 使用離屏快照，避免 key window 是直向 iPhone 而裁切
    @Test
    func dashboardView_大尺寸iPhone橫向_KPI維持在hero下方() {
        // Given
        let viewState = makeOverviewState()

        // When
        let view = DashboardView(
            viewState: viewState,
            send: { _ in },
            language: .traditionalChinese
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.horizontalSizeClass, .regular)
            .environment(\.verticalSizeClass, .compact)
            .frame(width: 956, height: 440)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證帳本載入前顯示骨架：hero 卡、四格 KPI 與清單的佔位區塊，延遲出現的轉圈不列入基準，畫面符合基準圖
    ///
    /// - Note: 水平 `.compact`、垂直 `.regular` 模擬 iPhone 直向，不依賴 snapshot host 的尺寸分類
    @Test
    func dashboardView_載入中_顯示載入骨架() {
        // Given
        let viewState = DashboardViewState(content: .loading)

        // When
        let view = DashboardView(
            viewState: viewState,
            send: { _ in },
            language: .traditionalChinese
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.horizontalSizeClass, .compact)
            .environment(\.verticalSizeClass, .regular)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證帳本載入完成但沒有任何訂單時，以首次使用畫面取代總覽，不顯示統計區段，畫面符合基準圖
    ///
    /// - Note: 水平 `.compact`、垂直 `.regular` 模擬 iPhone 直向，不依賴 snapshot host 的尺寸分類
    /// - Note: 使用離屏快照，避免 key window 是直向 iPhone 而裁切
    @Test
    func dashboardView_已載入無訂單_顯示首次使用畫面() {
        // Given
        let viewState = DashboardViewState(content: .onboarding)

        // When
        let view = DashboardView(
            viewState: viewState,
            send: { _ in },
            language: .traditionalChinese
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.horizontalSizeClass, .compact)
            .environment(\.verticalSizeClass, .regular)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }
}

// MARK: - Nested Types

extension SnapshotDashboardTests {

    /// 總覽要驗證的外觀與字級
    enum AppearanceVariant: String, CaseIterable, Sendable {

        /// 深色外觀，字級不變
        case dark

        /// 支援範圍內最大的字級 (AX3)，淺色外觀
        case largestText

        /// 顏色的外觀
        var colorScheme: ColorScheme {
            self == .dark ? .dark : .light
        }

        /// 解析動態色彩時使用的外觀
        var interfaceStyle: UIUserInterfaceStyle {
            self == .dark ? .dark : .light
        }

        /// 文字大小
        var dynamicTypeSize: DynamicTypeSize {
            self == .largestText ? .accessibility3 : .large
        }

        /// 看得到整個總覽的高度
        var height: CGFloat {
            self == .largestText ? 4_200 : 1_800
        }
    }
}

// MARK: - Private Method

private extension SnapshotDashboardTests {

    /// 範例帳本在 2026 年 4 月 30 日的總覽統計，沒有上月可以比較
    ///
    /// - Parameters:
    ///   - month: 本月的指標，預設是範例帳本的數字
    ///   - goal: 月目標，預設是 80,000 元
    ///   - ongoingCampaigns: 進行中的開團，預設沒有
    /// - Returns: 顯示統計的畫面狀態
    func makeOverviewState(
        month: DashboardMonth? = nil,
        goal: DashboardGoal = DashboardGoal(amount: 80_000, progress: 0.1110454, percent: 11),
        ongoingCampaigns: [DashboardOngoingCampaign] = []
    ) -> DashboardViewState {
        DashboardViewState(
            content: .overview(
                DashboardOverview(
                    calculatedAt: TestEnvironment.fixedNow,
                    timeZone: TimeZone(secondsFromGMT: 0),
                    month: month ?? DashboardMonth(
                        revenue: 53_780,
                        cost: .literal("44896.368"),
                        profit: .literal("8883.632"),
                        margin: .literal("0.1651846783"),
                        orderCount: 7,
                        revenueChange: nil,
                        costChange: nil,
                        profitChange: nil,
                        marginChange: nil
                    ),
                    activeOrderCount: 4,
                    goal: goal,
                    profitTrend: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 8_883.632],
                    ongoingCampaigns: ongoingCampaigns,
                    recentOrders: makeRecentOrders()
                )
            )
        )
    }

    /// 收入與成本都是十位數、獲利為負的本月指標，最大字級時原本的大小放不進一行
    ///
    /// - Returns: 沒有上月可以比較的本月指標
    func makeLargeAmountMonth() -> DashboardMonth {
        DashboardMonth(
            revenue: 1_234_567_890,
            cost: 1_246_913_568,
            profit: -12_345_678,
            margin: .literal("-0.01"),
            orderCount: 128,
            revenueChange: nil,
            costChange: nil,
            profitChange: nil,
            marginChange: nil
        )
    }

    /// 範例帳本進行中的四月韓國團，還沒有訂單到貨
    ///
    /// - Returns: 進行中的開團
    func makeOngoingCampaign() -> DashboardOngoingCampaign {
        DashboardOngoingCampaign(
            id: "CMP-SAMPLE-KR-APR",
            name: "四月韓國團",
            orderCount: 3,
            receivables: 16_780,
            receivedAmount: 11_800,
            receivedRatio: 0.7032181168057211,
            arrivedCount: 0,
            activeCount: 3,
            deliveryRatio: 0
        )
    }

    /// 名稱、筆數與金額都很長的開團，最大字級時名稱與摘要都放不進一行
    ///
    /// - Returns: 進行中的開團
    func makeLargeAmountCampaign() -> DashboardOngoingCampaign {
        DashboardOngoingCampaign(
            id: "CMP-SAMPLE-LARGE",
            name: "四月韓國春季服飾與美妝聯合團",
            orderCount: 128,
            receivables: 1_234_567_890,
            receivedAmount: 868_168_935,
            receivedRatio: 0.7032171,
            arrivedCount: 0,
            activeCount: 128,
            deliveryRatio: 0
        )
    }

    /// 範例帳本日期最近的四筆訂單
    ///
    /// - Returns: 由新到舊的近期訂單
    func makeRecentOrders() -> [DashboardRecentOrder] {
        [
            DashboardRecentOrder(
                id: "BL-2604-018",
                customerName: "林書宇",
                status: .shipping,
                date: Date(timeIntervalSince1970: 1_777_161_600),
                itemSummary: "Tamburins 香水 Chamo 50ml x1\nGentle Monster Her 02 x1",
                categories: ["美妝"],
                revenue: 11_800,
                profit: .literal("2374.62")
            ),
            DashboardRecentOrder(
                id: "BL-2604-017",
                customerName: "Mika 周",
                status: .purchased,
                date: Date(timeIntervalSince1970: 1_776_988_800),
                itemSummary: "Snidel 春季針織外套 (M) x1",
                categories: ["服飾"],
                revenue: 4_980,
                profit: .literal("604.60475")
            ),
            DashboardRecentOrder(
                id: "BL-2604-016",
                customerName: "Ariel 陳",
                status: .delivered,
                date: Date(timeIntervalSince1970: 1_776_816_000),
                itemSummary: "Aesop Rōzu Eau de Parfum 50ml x1\nHera Black Cushion #21 x2",
                categories: ["美妝"],
                revenue: 9_890,
                profit: .literal("1064.448")
            ),
            DashboardRecentOrder(
                id: "BL-2604-015",
                customerName: "Joyce 黃",
                status: .quoting,
                date: Date(timeIntervalSince1970: 1_776_729_600),
                itemSummary: "Polène Numéro Un Nano 米色 x1",
                categories: ["精品"],
                revenue: 0,
                profit: .literal("-14783.92")
            ),
        ]
    }
}
