//
//  SnapshotInsightsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/5.
//

import Foundation
import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// `InsightsView` 的快照測試，涵蓋各尺寸分類、資料狀態、深色外觀與最大字級
@MainActor
struct SnapshotInsightsTests {

    /// 驗證洞察頁有統計時顯示分析畫面，畫面符合基準圖
    ///
    /// - Note: 以固定的值建立畫面，不建立共用 Store
    /// - Note: 水平 `.compact`、垂直 `.regular` 模擬 iPhone 直向，不依賴 snapshot host 的尺寸分類
    @Test
    func insightsView_一般洞察資料_符合基準圖() {
        // Given
        let viewState = makeViewState(campaignRanks: [])

        // When
        let view = InsightsView(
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

    /// 驗證寬版 (iPad 的 `regular` 寬度) 洞察頁的卡片依固定順序垂直排列，內容限寬置中，畫面符合基準圖
    ///
    /// - Note: 使用離屏快照，避免 key window 尺寸造成不穩定
    @Test
    func insightsView_寬版_卡片依固定順序垂直排列() {
        // Given
        let viewState = makeViewState(campaignRanks: [])

        // When
        let view = InsightsView(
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

    /// 驗證大尺寸 iPhone 橫向 (水平 `regular`、垂直 `compact`，寬 956) 的洞察頁，兩張卡上下堆疊，畫面符合基準圖
    ///
    /// - Note: 所有寬度都依同一順序垂直排列，寬度超過閱讀上限時內容置中
    /// - Note: 高度加到 1000 是為了讓兩張卡完整露出
    /// - Note: 使用離屏快照，避免 key window 是直向 iPhone 而裁切
    @Test
    func insightsView_大尺寸iPhone橫向_類別排行與成本結構上下堆疊() {
        // Given
        let viewState = makeViewState(campaignRanks: [])

        // When
        let view = InsightsView(
            viewState: viewState,
            send: { _ in },
            language: .traditionalChinese
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.horizontalSizeClass, .regular)
            .environment(\.verticalSizeClass, .compact)
            .frame(width: 956, height: 1000)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證洞察資料載入前顯示骨架：範圍列、趨勢卡與排行卡的佔位區塊，延遲出現的轉圈不列入基準，畫面符合基準圖
    ///
    /// - Note: 以固定的值建立畫面，不建立共用 Store
    /// - Note: 水平 `.compact`、垂直 `.regular` 模擬 iPhone 直向，不依賴 snapshot host 的尺寸分類
    @Test
    func insightsView_載入中_顯示載入骨架() {
        // Given
        let viewState = InsightsViewState(selectedRange: .twelveMonths, content: .loading)

        // When
        let view = InsightsView(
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

    /// 驗證訂單載入完成但沒有任何訂單時，以空狀態取代分析內容，引導使用者先建立訂單，畫面符合基準圖
    ///
    /// - Note: 以固定的值建立畫面，不建立共用 Store
    /// - Note: 水平 `.compact`、垂直 `.regular` 模擬 iPhone 直向，不依賴 snapshot host 的尺寸分類
    /// - Note: 使用離屏快照，避免 key window 是直向 iPhone 而裁切
    @Test
    func insightsView_已載入無訂單_顯示空狀態() {
        // Given
        let viewState = InsightsViewState(selectedRange: .twelveMonths, content: .empty)

        // When
        let view = InsightsView(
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

    /// 驗證分析頁有開團排行時，於成本結構卡下方顯示每團毛利排行卡，畫面符合基準圖
    ///
    /// - Note: 排行卡只在有可排行的開團時出現，其餘測試不帶開團，因此不含此卡
    /// - Note: 高度加到 1800 讓排行卡露出
    /// - Note: 以固定的值建立畫面，不建立共用 Store
    /// - Note: 水平 `.compact`、垂直 `.regular` 模擬 iPhone 直向，不依賴 snapshot host 的尺寸分類
    /// - Note: 使用離屏快照，避免 key window 是直向 iPhone 而裁切
    @Test
    func insightsView_帶開團資料_顯示每團毛利排行卡() {
        // Given
        let viewState = makeViewState(campaignRanks: [
            CampaignProfitRank(
                id: "CMP-SAMPLE-JP-MAR",
                rank: 1,
                campaignName: "三月日本團",
                profit: .literal("1064.448"),
                ratio: 1
            ),
            CampaignProfitRank(
                id: "CMP-SAMPLE-KR-APR",
                rank: 2,
                campaignName: "四月韓國團",
                profit: .literal("-11804.69525"),
                ratio: 0
            ),
        ])

        // When
        let view = InsightsView(
            viewState: viewState,
            send: { _ in },
            language: .traditionalChinese
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.horizontalSizeClass, .compact)
            .environment(\.verticalSizeClass, .regular)
            .frame(width: 393, height: 1_800)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證深色外觀與最大字級時，各張分析卡的文字都看得到，畫面符合基準圖
    ///
    /// - Note: 帶開團排行，讓每張卡都出現
    /// - Note: 最大字級的列改為上下排列、熱力圖改為左右捲動，加高畫面露出完整內容
    /// - Note: 最大字級的總獲利比卡片寬，看得出縮小後仍是完整的一行
    /// - Note: 最大字級的走勢只放最後兩個月，十二個月的軸標在這個字級會重疊
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func insightsView_不同外觀與字級_文字都看得到(variant: AppearanceVariant) {
        // Given
        let viewState = makeViewState(
            campaignRanks: [
                CampaignProfitRank(
                    id: "CMP-SAMPLE-JP-MAR",
                    rank: 1,
                    campaignName: "三月日本團",
                    profit: .literal("1064.448") * variant.amountScale,
                    ratio: 1
                ),
                CampaignProfitRank(
                    id: "CMP-SAMPLE-KR-APR",
                    rank: 2,
                    campaignName: "四月韓國團",
                    profit: .literal("-11804.69525") * variant.amountScale,
                    ratio: 0
                ),
            ],
            trend: variant == .largestText ? Array(makeTrend().suffix(2)) : nil,
            amountScale: variant.amountScale
        )

        // When
        let view = InsightsView(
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

    /// 驗證 393 點寬最大輔助字級下，成本結構卡的圓餅圖與中心文字留在卡片內，圖例完整呈現
    ///
    /// - Note: 高度足以容納圓餅圖、中心文字與圖例
    /// - Note: 使用固定的三筆成本區塊資料
    /// - Note: 總額是十位數，原本的大小放不進一行，看得出縮小後仍是完整的一行
    @Test
    func insightsCostStructureCard_393點寬最大輔助字級_圓餅圖與中心文字留在卡片內() {
        // Given
        let segments = [
            InsightsCostSegment(
                kind: .itemCost,
                title: .catalog("orders.detail.label.itemCost"),
                value: 12_000,
                tone: .accent
            ),
            InsightsCostSegment(
                kind: .domesticShipping,
                title: .catalog("orders.detail.label.localShipping"),
                value: 1_500,
                tone: .teal
            ),
            InsightsCostSegment(
                kind: .fee(name: "包材費"),
                title: .verbatim("包材費"),
                value: 900,
                tone: .orange
            ),
        ]
        let slices = segments.map {
            InsightsCostSlice($0, locale: AppLanguage.traditionalChinese.locale)
        }

        // When
        let view = InsightsCostStructureCard(slices: slices, totalCost: 5_335_687_890)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.dynamicTypeSize, .accessibility5)
            .frame(width: 393, height: 900, alignment: .top)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    // spectra-scenario: color-system-foundation / Data types describe colors with tones / cost segment tones
    // spectra-scenario: chart-accessibility / Existing colors are unchanged
    /// 驗證成本結構卡依規格表格的色盤顏色欄，為七種語意色調的圓環區段與圖例圓點著色，基準圖由目視逐列核對
    ///
    /// - Note: 固定區塊依序是商品金額 (accent)、國內運費 (teal)、國際運費 (purple)、外國國內運費 (indigo)
    /// - Note: 其後三個費用區塊依建構順序取 orange、pink、yellow，不經名稱排序
    /// - Note: 金額各不相同且都大於 0，讓每段圓環與每列圖例都看得到
    /// - Note: 使用預設動態字級，高度足以容納圓餅圖與七列圖例
    @Test
    func insightsCostStructureCard_七種色調_圓環與圖例依色盤顏色著色() {
        // Given
        let segments = [
            InsightsCostSegment(
                kind: .itemCost,
                title: .catalog("orders.detail.label.itemCost"),
                value: 6_000,
                tone: .accent
            ),
            InsightsCostSegment(
                kind: .domesticShipping,
                title: .catalog("orders.detail.label.localShipping"),
                value: 2_400,
                tone: .teal
            ),
            InsightsCostSegment(
                kind: .internationalShipping,
                title: .catalog("orders.detail.label.internationalShipping"),
                value: 3_600,
                tone: .purple
            ),
            InsightsCostSegment(
                kind: .foreignDomesticShipping,
                title: .catalog("orders.detail.label.foreignLocalShipping"),
                value: 1_800,
                tone: .indigo
            ),
            InsightsCostSegment(
                kind: .fee(name: "包材費"),
                title: .verbatim("包材費"),
                value: 2_000,
                tone: .orange
            ),
            InsightsCostSegment(
                kind: .fee(name: "平台費"),
                title: .verbatim("平台費"),
                value: 1_400,
                tone: .pink
            ),
            InsightsCostSegment(
                kind: .fee(name: "木箱費"),
                title: .verbatim("木箱費"),
                value: 1_000,
                tone: .yellow
            ),
        ]
        let slices = segments.map {
            InsightsCostSlice($0, locale: AppLanguage.traditionalChinese.locale)
        }

        // When
        let view = InsightsCostStructureCard(slices: slices, totalCost: 18_200)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 520, alignment: .top)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    // spectra-scenario: content-truthfulness / A cost breakdown without costs
    /// 驗證沒有任何成本時，成本結構卡只顯示標題與尚無成本資料的說明，不畫圓環與圖例，畫面符合基準圖
    @Test
    func insightsCostStructureCard_沒有成本_顯示說明而不畫圓環() {
        // Given
        let slices: [InsightsCostSlice] = []

        // When
        let view = InsightsCostStructureCard(slices: slices, totalCost: 0)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 160, alignment: .top)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證 393 點寬最大輔助字級下，走勢卡的長條圖軸標依放大後的間距抽樣，不互相重疊
    ///
    /// - Note: 標籤採正式 `.twelveMonths` 的 `yy/MM` 格式，結束於 `fixedNow` 所在的 2026/04
    /// - Note: 使用十二個月的固定走勢資料，高度足以容納整張走勢卡
    @Test
    func insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊() {
        // Given
        let monthLabels = [
            "25/05",
            "25/06",
            "25/07",
            "25/08",
            "25/09",
            "25/10",
            "25/11",
            "25/12",
            "26/01",
            "26/02",
            "26/03",
            "26/04",
        ]
        let bars = monthLabels.enumerated().map { index, label in
            BLBarChartValue(
                label: label,
                value: Double((index + 1) * 100),
                valueDescription: "NT$\((index + 1) * 100)"
            )
        }

        // When
        let view = InsightsTrendCard(
            bars: bars,
            delta: "↑ 18.5%",
            range: .twelveMonths,
            totalProfit: 5_900,
            trend: .up
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.dynamicTypeSize, .accessibility5)
            .frame(width: 393, height: 900, alignment: .top)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證橫排版面最大的字級下，類別名稱與金額都很長時由名稱換行，金額維持原本的大小
    ///
    /// - Note: 第二列的名稱只有一行，金額要和第一列一樣大，不因列的高度較矮而縮小
    @Test
    func insightsCategoryCard_橫排最大字級名稱與金額都很長_由名稱換行() {
        // Given
        let categories = [
            InsightsCategory(
                name: "韓國保養品與彩妝組合 (含限量聯名款與週年慶贈品)",
                profit: -1_234_567_890,
                ratio: 1
            ),
            InsightsCategory(name: "服飾", profit: 1_825, ratio: 0.1),
        ]

        // When
        let view = InsightsCategoryCard(categories: categories) { _ in
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.dynamicTypeSize, .xxxLarge)
            .frame(width: 361, height: 400, alignment: .top)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證橫排版面最大的字級下，總成本有十位數時縮小在圓環中央，不壓到圓環
    ///
    /// - Note: 其中一項費用的名稱很長，圖例由名稱換行，金額維持原本的大小
    @Test
    func insightsCostStructureCard_橫排最大字級總成本有十位數_不壓到圓環() {
        // Given
        let segments = [
            InsightsCostSegment(
                kind: .itemCost,
                title: .catalog("orders.detail.label.itemCost"),
                value: 4_101_120_000,
                tone: .accent
            ),
            InsightsCostSegment(
                kind: .fee(name: "國際快遞與清關代辦費 (含保險)"),
                title: .verbatim("國際快遞與清關代辦費 (含保險)"),
                value: 1_234_567_890,
                tone: .orange
            ),
        ]
        let slices = segments.map {
            InsightsCostSlice($0, locale: AppLanguage.traditionalChinese.locale)
        }

        // When
        let view = InsightsCostStructureCard(slices: slices, totalCost: 5_335_687_890)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.dynamicTypeSize, .xxxLarge)
            .frame(width: 361, height: 400, alignment: .top)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證 393 點寬最大輔助字級下，類別排行列的金額保持單行不斷字，名稱負責換行
    ///
    /// - Note: 使用三個固定類別資料，高度足以容納整張排行卡
    @Test
    func insightsCategoryCard_393點寬最大輔助字級_金額不斷字() {
        // Given
        let categories = [
            InsightsCategory(name: "美妝保養", profit: 8_600, ratio: 1),
            InsightsCategory(name: "服飾配件", profit: 5_200, ratio: 0.6),
            InsightsCategory(name: "零食", profit: 1_900, ratio: 0.22),
        ]

        // When
        let view = InsightsCategoryCard(categories: categories) { _ in
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.dynamicTypeSize, .accessibility5)
            .frame(width: 393, height: 580, alignment: .top)

        // Then
        assertSnapshot(of: view, as: .image)
    }
}

// MARK: - Nested Types

extension SnapshotInsightsTests {

    /// 分析頁要驗證的外觀與字級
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

        /// 金額同乘的倍數，最大字級放大到總獲利放不進一行
        var amountScale: Decimal {
            self == .largestText ? 150_000 : 1
        }

        /// 看得到完整畫面的高度
        var height: CGFloat {
            self == .largestText ? 3_300 : 1_800
        }
    }
}

// MARK: - Private Method

private extension SnapshotInsightsTests {

    /// 建立選取過去 12 個月、只有 2026 年 4 月有訂單的分析頁
    ///
    /// - Parameters:
    ///   - campaignRanks: 每團毛利排行，沒有時不顯示排行卡
    ///   - trend: 走勢，預設是過去 12 個月
    ///   - amountScale: 其他卡片的金額同乘的倍數，預設不放大
    /// - Returns: 有統計的分析頁
    /// - Note: 數字是範例訂單以 2026-04-30 (UTC) 為現在算出的結果，和基準圖一致
    func makeViewState(
        campaignRanks: [CampaignProfitRank],
        trend: [InsightsTrendBucket]? = nil,
        amountScale: Decimal = 1
    ) -> InsightsViewState {
        InsightsViewState(
            selectedRange: .twelveMonths,
            content: .analytics(
                InsightsAnalytics(
                    range: .twelveMonths,
                    trend: trend ?? makeTrend(),
                    totalProfit: .literal("8883.632") * amountScale,
                    profitChange: .noComparison,
                    categories: [
                        InsightsCategory(
                            name: "美妝",
                            profit: .literal("5395.64525") * amountScale,
                            ratio: 1
                        ),
                        InsightsCategory(
                            name: "服飾",
                            profit: .literal("1825.32875") * amountScale,
                            ratio: 0.33829665691976324
                        ),
                    ],
                    costSegments: makeCostSegments(amountScale: amountScale),
                    totalCost: .literal("44896.368") * amountScale,
                    campaignRanks: campaignRanks,
                    heatmap: makeHeatmap()
                )
            )
        )
    }

    /// 建立過去 12 個月的走勢，只有最後一個月有獲利
    ///
    /// - Returns: 由舊到新的走勢段
    func makeTrend() -> [InsightsTrendBucket] {
        let emptyMonths = [
            "25/05",
            "25/06",
            "25/07",
            "25/08",
            "25/09",
            "25/10",
            "25/11",
            "25/12",
            "26/01",
            "26/02",
            "26/03",
        ]
        return emptyMonths.map { InsightsTrendBucket(label: $0, profit: 0) } + [
            InsightsTrendBucket(label: "26/04", profit: .literal("8883.632")),
        ]
    }

    /// 建立三個固定成本與兩項費用的成本結構
    ///
    /// - Parameter amountScale: 金額同乘的倍數
    /// - Returns: 依顯示順序的成本區塊
    func makeCostSegments(amountScale: Decimal) -> [InsightsCostSegment] {
        [
            InsightsCostSegment(
                kind: .itemCost,
                title: .catalog("orders.detail.label.itemCost"),
                value: .literal("41011.2") * amountScale,
                tone: .accent
            ),
            InsightsCostSegment(
                kind: .domesticShipping,
                title: .catalog("orders.detail.label.localShipping"),
                value: 450 * amountScale,
                tone: .teal
            ),
            InsightsCostSegment(
                kind: .internationalShipping,
                title: .catalog("orders.detail.label.internationalShipping"),
                value: 2_270 * amountScale,
                tone: .purple
            ),
            InsightsCostSegment(
                kind: .fee(name: "平台手續費"),
                title: .verbatim("平台手續費"),
                value: 550 * amountScale,
                tone: .orange
            ),
            InsightsCostSegment(
                kind: .fee(name: "刷卡手續費"),
                title: .verbatim("刷卡手續費"),
                value: .literal("615.168") * amountScale,
                tone: .pink
            ),
        ]
    }

    /// 建立八筆訂單各落在不同日子的熱力圖
    ///
    /// - Returns: 每格一筆訂單的熱力圖
    func makeHeatmap() -> InsightsHeatmap {
        InsightsHeatmap(
            cells: [
                InsightsHeatmap.Key(week: 4, weekday: 6): 1,
                InsightsHeatmap.Key(week: 5, weekday: 2): 1,
                InsightsHeatmap.Key(week: 5, weekday: 5): 1,
                InsightsHeatmap.Key(week: 6, weekday: 0): 1,
                InsightsHeatmap.Key(week: 6, weekday: 1): 1,
                InsightsHeatmap.Key(week: 6, weekday: 2): 1,
                InsightsHeatmap.Key(week: 6, weekday: 4): 1,
                InsightsHeatmap.Key(week: 6, weekday: 6): 1,
            ],
            maxCount: 1
        )
    }
}
