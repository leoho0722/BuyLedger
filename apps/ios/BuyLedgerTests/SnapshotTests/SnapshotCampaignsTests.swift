//
//  SnapshotCampaignsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/2.
//

import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// `CampaignListView` 的快照測試，涵蓋各語系、分組方式與選取狀態
@MainActor
struct SnapshotCampaignsTests {

    // MARK: - Properties

    /// 今天的開團，兩筆訂單各收到一半左右
    private let today = CampaignListItem(
        id: "campaign-today",
        name: "今日現貨團",
        status: .ongoing,
        isSettled: false,
        openDate: SnapshotTestData.campaignDate(daysAgo: 0),
        figures: CampaignListFigures(
            orderCount: 2,
            receivables: 2_000,
            receivedAmount: 1_200,
            receivedRatio: 0.6,
            arrivedCount: 1,
            activeCount: 2,
            deliveryRatio: 0.5
        )
    )

    /// 昨天的開團，三筆訂單中兩筆到貨
    private let yesterday = CampaignListItem(
        id: "campaign-yesterday",
        name: "昨日預購團",
        status: .closed,
        isSettled: false,
        openDate: SnapshotTestData.campaignDate(daysAgo: 1),
        figures: CampaignListFigures(
            orderCount: 3,
            receivables: 4_800,
            receivedAmount: 2_400,
            receivedRatio: 0.5,
            arrivedCount: 2,
            activeCount: 3,
            deliveryRatio: 2.0 / 3.0
        )
    )

    /// 同月較早一天的開團，已結團且全部收款
    private let earlier = CampaignListItem(
        id: "campaign-april-10",
        name: "四月韓國團",
        status: .closed,
        isSettled: true,
        openDate: SnapshotTestData.campaignDate(daysAgo: 20),
        figures: CampaignListFigures(
            orderCount: 2,
            receivables: 6_400,
            receivedAmount: 6_400,
            receivedRatio: 1,
            arrivedCount: 2,
            activeCount: 2,
            deliveryRatio: 1
        )
    )

    /// 驗證按日分組時依序顯示今天、昨天與同年較早一天的區段，各列帶訂單筆數、應收金額與進度，畫面符合基準圖
    @Test
    func campaignListView_依日分組含今天與昨天_符合基準圖() {
        // Given
        let viewState = makeRecentDaysViewState()

        // When
        let view = makeListView(viewState, language: .traditionalChinese)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證按月分組時，同一個月的區段下，子標題依序顯示今天、昨天與較早一天的日期，畫面符合基準圖
    @Test
    func campaignListView_依月分組_符合基準圖() {
        // Given
        let viewState = makeMonthViewState()

        // When
        let view = makeListView(viewState, language: .traditionalChinese)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證按年分組時，同一年的區段下，子標題依序顯示四月、三月與一月，每列上方帶開團日期，畫面符合基準圖
    @Test
    func campaignListView_依年分組_符合基準圖() {
        // Given
        let viewState = makeYearViewState()

        // When
        let view = makeListView(viewState, language: .traditionalChinese)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證英文語系按月分組時，子標題顯示 Today 與 Yesterday，畫面符合基準圖
    @Test
    func campaignListView_英文月分組_符合基準圖() {
        // Given
        let viewState = makeMonthViewState()

        // When
        let view = makeListView(viewState, language: .english)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證按日分組時，同一天的三個開團落在同一組卡片，另一天的一個開團獨立成卡，畫面符合基準圖
    @Test
    func campaignListView_依日分組同日三筆與他日一筆_符合基準圖() {
        // Given
        let todayStart = dayStart(daysAgo: 0)
        let yesterdayStart = dayStart(daysAgo: 1)
        let viewState = makeViewState(
            sections: [
                CampaignDateSection(
                    id: todayStart,
                    title: .day(todayStart),
                    subgroups: [
                        CampaignSubgroup(
                            id: todayStart,
                            title: nil,
                            campaigns: ["今日限量團", "今日現貨團", "今日預購團"].map {
                                makeEmptyItem(name: $0, status: .ongoing, daysAgo: 0)
                            }
                        ),
                    ]
                ),
                CampaignDateSection(
                    id: yesterdayStart,
                    title: .day(yesterdayStart),
                    subgroups: [
                        CampaignSubgroup(
                            id: yesterdayStart,
                            title: nil,
                            campaigns: [
                                makeEmptyItem(name: "昨日預購團", status: .closed, daysAgo: 1),
                            ]
                        ),
                    ]
                ),
            ],
            grouping: .day
        )

        // When
        let view = makeListView(viewState, language: .traditionalChinese)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證選取一筆開團時，那一列沒有底色，外觀和其他列相同，畫面符合基準圖
    ///
    /// - Note: 選取特徵由 `CampaignsAdaptiveLayoutUITests` 守
    // spectra-scenario: navigation-path-integrity / The selected campaign row looks like the other rows
    @Test
    func campaignListView_選取其中一筆開團_選取的列沒有底色() {
        // Given
        let viewState = makeRecentDaysViewState()

        // When
        let view = makeListView(
            viewState,
            language: .traditionalChinese,
            selectedCampaignID: earlier.id
        )

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證深色外觀與最大字級時，團名、狀態標記、金額與進度都看得到，畫面符合基準圖
    ///
    /// - Note: 最大字級的列改為上下排列，高度加到 3000 露出完整列表；金額換成原本大小放不下一行的數字
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    /// - Throws: 找不到主視窗時丟出，測試以失敗結束
    @Test("開團列表的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func campaignListView_不同外觀與字級_文字都看得到(variant: AppearanceVariant) throws {
        // Given
        let viewState = makeRecentDaysViewState(
            amountScale: variant == .largestText ? 1_234_567 : 1
        )

        // When
        let view = makeListView(
            viewState,
            language: .traditionalChinese,
            height: variant.height(regular: 852, largest: 3_000)
        )
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
        let image = try TallViewImageRenderer().image(
            of: view,
            interfaceStyle: variant.interfaceStyle
        )

        // Then
        assertSnapshot(of: image, as: .image, named: variant.rawValue)
    }

    // spectra-scenario: campaign-management / Orders cannot be read
    /// 驗證讀不到訂單時仍列出開團與狀態，彙總顯示「—」，最上方有說明與重試鍵，畫面符合基準圖
    @Test
    func campaignListView_讀不到訂單_列出開團並可重試() {
        // Given
        let viewState = CampaignListViewState.makeSample(
            items: [today, yesterday, earlier].map { $0.removingFigures() },
            isOrderReadFailed: true
        )

        // When
        let view = makeListView(viewState, language: .traditionalChinese)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證從未讀到開團就失敗時，列表顯示載入失敗畫面與重試鍵，畫面符合基準圖
    @Test
    func campaignListView_載入失敗_符合基準圖() {
        // Given
        let viewState = CampaignListViewState.makeSample(content: .failed)

        // When
        let view = makeListView(viewState, language: .traditionalChinese)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }
}

// MARK: - Nested Types

extension SnapshotCampaignsTests {

    /// 開團列表要驗證的外觀與字級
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

        /// 取得看得到整個畫面內容的高度
        ///
        /// - Parameters:
        ///   - regular: 一般字級的高度
        ///   - largest: 最大字級的高度
        /// - Returns: 這個字級使用的高度
        func height(regular: CGFloat, largest: CGFloat) -> CGFloat {
            self == .largestText ? largest : regular
        }
    }
}

// MARK: - Private Method

private extension SnapshotCampaignsTests {

    /// 取得距固定現在時間指定天數的當日起點；固定現在時間就是 UTC 的零點
    ///
    /// - Parameter days: 距離固定現在時間的天數
    /// - Returns: 對應日期的起點
    func dayStart(daysAgo days: Int) -> Date {
        TestEnvironment.fixedNow.addingTimeInterval(TimeInterval(-days * 86_400))
    }

    /// 建立沒有訂單的開團
    ///
    /// - Parameters:
    ///   - name: 開團名稱，也作為識別值
    ///   - status: 是否仍在收單
    ///   - days: 開團日期距離固定現在時間的天數
    /// - Returns: 訂單筆數與金額都是 0 的開團
    func makeEmptyItem(
        name: String,
        status: CampaignStatus,
        daysAgo days: Int
    ) -> CampaignListItem {
        CampaignListItem(
            id: name,
            name: name,
            status: status,
            isSettled: false,
            openDate: SnapshotTestData.campaignDate(daysAgo: days),
            figures: CampaignListFigures(
                orderCount: 0,
                receivables: 0,
                receivedAmount: 0,
                receivedRatio: 0,
                arrivedCount: 0,
                activeCount: 0,
                deliveryRatio: 0
            )
        )
    }

    /// 建立列出指定區段的清單內容，標題依據固定現在時間與 UTC 西曆
    ///
    /// - Parameters:
    ///   - sections: 由新到舊的日期區段
    ///   - grouping: 日期分組的單位
    /// - Returns: 已載入的清單內容
    func makeViewState(
        sections: [CampaignDateSection],
        grouping: CampaignGrouping
    ) -> CampaignListViewState {
        .makeSample(
            content: .sections(
                sections,
                dateContext: CampaignDateContext(
                    now: TestEnvironment.fixedNow,
                    calendar: TestEnvironment.fixedCalendar()
                )
            ),
            grouping: grouping
        )
    }

    /// 建立今天、昨天與同月較早一天各有一個開團、依日分組的清單內容
    ///
    /// - Parameter amountScale: 金額放大的倍數
    /// - Returns: 三個區段的清單內容
    func makeRecentDaysViewState(amountScale: Decimal = 1) -> CampaignListViewState {
        let sections = [(today, 0), (yesterday, 1), (earlier, 20)].map { item, days in
            CampaignDateSection(
                id: dayStart(daysAgo: days),
                title: .day(dayStart(daysAgo: days)),
                subgroups: [
                    CampaignSubgroup(
                        id: dayStart(daysAgo: days),
                        title: nil,
                        campaigns: [enlarging(item, by: amountScale)]
                    ),
                ]
            )
        }
        return makeViewState(sections: sections, grouping: .day)
    }

    /// 放大開團的應收與已收金額，筆數與比例不變
    ///
    /// - Parameters:
    ///   - item: 要放大的開團
    ///   - scale: 放大的倍數
    /// - Returns: 金額放大後的開團
    func enlarging(_ item: CampaignListItem, by scale: Decimal) -> CampaignListItem {
        CampaignListItem(
            id: item.id,
            name: item.name,
            status: item.status,
            isSettled: item.isSettled,
            openDate: item.openDate,
            figures: item.figures.map {
                CampaignListFigures(
                    orderCount: $0.orderCount,
                    receivables: $0.receivables.map { $0 * scale },
                    receivedAmount: $0.receivedAmount.map { $0 * scale },
                    receivedRatio: $0.receivedRatio,
                    arrivedCount: $0.arrivedCount,
                    activeCount: $0.activeCount,
                    deliveryRatio: $0.deliveryRatio
                )
            }
        )
    }

    /// 建立同一個月的三個開團依月分組的清單內容
    ///
    /// - Returns: 一個月份區段、三個日期子群組的清單內容
    func makeMonthViewState() -> CampaignListViewState {
        // 固定現在時間是 4 月 30 日
        let monthStart = dayStart(daysAgo: 29)
        let subgroups = [(today, 0), (yesterday, 1), (earlier, 20)].map { item, days in
            CampaignSubgroup(
                id: dayStart(daysAgo: days),
                title: .day(dayStart(daysAgo: days)),
                campaigns: [item]
            )
        }
        return makeViewState(
            sections: [
                CampaignDateSection(
                    id: monthStart,
                    title: .yearMonth(monthStart),
                    subgroups: subgroups
                ),
            ],
            grouping: .month
        )
    }

    /// 建立四月、三月與一月各有一個開團、依年分組的清單內容
    ///
    /// - Returns: 一個年份區段、三個月份子群組的清單內容
    func makeYearViewState() -> CampaignListViewState {
        let april = CampaignListItem(
            id: "campaign-april-29",
            name: "四月預購團",
            status: .ongoing,
            isSettled: false,
            openDate: SnapshotTestData.campaignDate(daysAgo: 1),
            figures: CampaignListFigures(
                orderCount: 2,
                receivables: 3_600,
                receivedAmount: 2_400,
                receivedRatio: 2.0 / 3.0,
                arrivedCount: 1,
                activeCount: 2,
                deliveryRatio: 0.5
            )
        )
        let march = CampaignListItem(
            id: "campaign-march-12",
            name: "三月日本團",
            status: .closed,
            isSettled: true,
            openDate: SnapshotTestData.campaignDate(daysAgo: 49),
            figures: CampaignListFigures(
                orderCount: 1,
                receivables: 4_200,
                receivedAmount: 4_200,
                receivedRatio: 1,
                arrivedCount: 1,
                activeCount: 1,
                deliveryRatio: 1
            )
        )
        let january = CampaignListItem(
            id: "campaign-january-20",
            name: "一月年貨團",
            status: .closed,
            isSettled: true,
            openDate: SnapshotTestData.campaignDate(daysAgo: 100),
            figures: CampaignListFigures(
                orderCount: 2,
                receivables: 4_000,
                receivedAmount: 4_000,
                receivedRatio: 1,
                arrivedCount: 2,
                activeCount: 2,
                deliveryRatio: 1
            )
        )
        // 4 月 1 日、3 月 1 日與 1 月 1 日距離固定現在時間的天數
        let subgroups = [(april, 29), (march, 60), (january, 119)].map { item, days in
            CampaignSubgroup(
                id: dayStart(daysAgo: days),
                title: .month(dayStart(daysAgo: days)),
                campaigns: [item]
            )
        }
        let yearStart = dayStart(daysAgo: 119)
        return makeViewState(
            sections: [
                CampaignDateSection(id: yearStart, title: .year(yearStart), subgroups: subgroups),
            ],
            grouping: .year
        )
    }

    /// 建立列表的固定尺寸宿主，讓各案例只指定內容、語系、選取的開團與高度
    ///
    /// - Parameters:
    ///   - viewState: 待渲染的清單內容
    ///   - language: 根標題與環境使用的語系
    ///   - selectedCampaignID: 目前詳情對應的開團識別值，`nil` 表示沒有選取
    ///   - height: 宿主高度
    /// - Returns: 寬 393 的列表導覽宿主
    func makeListView(
        _ viewState: CampaignListViewState,
        language: AppLanguage,
        selectedCampaignID: Campaign.ID? = nil,
        height: CGFloat = 852
    ) -> some View {
        NavigationStack {
            CampaignListView(
                host: CampaignStoreFactory.Handle(fixed: viewState).host,
                send: { _ in },
                language: language,
                selection: ListSelection(read: { selectedCampaignID }, write: { _ in })
            )
        }
        .environment(\.locale, language.locale)
        .frame(width: 393, height: height)
    }
}
