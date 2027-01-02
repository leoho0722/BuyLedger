//
//  CampaignListViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `CampaignListViewState` 的單元測試，涵蓋清單內容、日期區段、篩選、確認與通知的對映
@MainActor
struct CampaignListViewStateTests {

    // MARK: - Properties

    /// 收下讀不懂的數值紀錄
    private let faults = EventLog()

    /// 對映使用的讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "開團清單", record: { faults.append($0) })
    }

    // spectra-scenario: campaign-management / No campaigns shows an empty state
    // spectra-scenario: campaign-management / Filter matches no campaign
    /// 驗證載入中、失敗、沒有開團、沒有符合篩選的開團各是一種內容
    @Test("載入中、失敗與兩種空狀態各是一種內容")
    func init_沒有開團可以顯示_分辨四種內容() {
        // Given
        let contents: [any Shared.CampaignListContent] = [
            Shared.CampaignListContent.Loading.shared,
            Shared.CampaignListContent.Failed.shared,
            makeLoaded(hasCampaigns: false),
            makeLoaded(hasCampaigns: true),
        ]

        // When
        let mapped = contents.map {
            CampaignListViewState(makeState(content: $0), reader: reader).content
        }

        // Then
        #expect(mapped == [.loading, .failed, .empty, .filteredEmpty])
    }

    // spectra-scenario: campaign-management / List row shows derived progress
    /// 驗證日期區段、沒有子標題的群組與開團的每個欄位都對映，標題依據的時間與時區一併保留
    ///
    /// - Throws: 系統不認得測試使用的時區時丟出錯誤
    @Test("日期區段與開團的每個欄位都對映")
    func init_有開團_區段與欄位逐一對映() throws {
        // Given
        let day = Shared.CampaignSectionTitle(kind: .DAY, dateEpochMillis: 1_775_750_400_000)
        let content = makeLoaded(
            hasCampaigns: true,
            sections: [
                Shared.CampaignSection(
                    title: day,
                    subgroups: [
                        Shared.CampaignSubgroup(title: nil, campaigns: [makeItem()]),
                    ]
                ),
            ]
        )
        let dateContext = CampaignDateContext(
            referenceEpochMillis: 1_775_779_200_000,
            timeZone: try #require(TimeZone(identifier: "Asia/Taipei"))
        )

        // When
        let viewState = CampaignListViewState(makeState(content: content), reader: reader)

        // Then
        let sectionStart = Date(timeIntervalSince1970: 1_775_750_400)
        let expected = CampaignDateSection(
            id: sectionStart,
            title: CampaignSectionTitle(kind: .day, date: sectionStart),
            subgroups: [
                CampaignSubgroup(
                    id: sectionStart,
                    title: nil,
                    campaigns: [
                        CampaignListItem(
                            id: "C1",
                            name: "四月韓國團",
                            status: .closed,
                            isSettled: true,
                            openDate: Date(timeIntervalSince1970: 1_775_779_200),
                            figures: CampaignListFigures(
                                orderCount: 3,
                                receivables: 16_780,
                                receivedAmount: Decimal(literal: "11800.5"),
                                receivedRatio: 0.7,
                                arrivedCount: 1,
                                expectedArrivalCount: 2,
                                arrivalRatio: 0.5
                            )
                        ),
                    ]
                ),
            ]
        )
        #expect(viewState.content == .sections([expected], dateContext: dateContext))
        #expect(faults.events == [])
    }

    // spectra-scenario: campaign-management / Switch grouping to month
    /// 驗證系統不認得時區時仍列出區段，標題沒有可以依據的時間，並記下欄位名稱
    @Test("系統不認得的時區沒有標題依據的時間，區段照常列出")
    func init_不認得的時區_沒有依據的時間並記下欄位名稱() {
        // Given
        let content = makeLoaded(
            hasCampaigns: true,
            sections: [makeSection(kind: .YEAR, subgroupKind: .MONTH)],
            timeZoneId: "Mars/Olympus"
        )

        // When
        let viewState = CampaignListViewState(
            makeState(content: content, grouping: .YEAR),
            reader: reader
        )

        // Then
        let sectionStart = Date(timeIntervalSince1970: 1_775_001_600)
        let subgroupStart = Date(timeIntervalSince1970: 1_775_750_400)
        let section = CampaignDateSection(
            id: sectionStart,
            title: CampaignSectionTitle(kind: .year, date: sectionStart),
            subgroups: [
                CampaignSubgroup(
                    id: subgroupStart,
                    title: CampaignSectionTitle(kind: .month, date: subgroupStart),
                    campaigns: []
                ),
            ]
        )
        #expect(viewState.content == .sections([section], dateContext: nil))
        #expect(faults.events == ["開團清單的欄位讀不懂：timeZoneId"])
    }

    /// 驗證月、年分組的頂層標題與各自的子標題對映成不同種類，子群組以自己的起始時刻識別
    ///
    /// - Throws: 系統不認得測試使用的時區時丟出錯誤
    @Test("月與年分組的標題和子標題對映成各自的種類")
    func init_月與年分組_標題對映成各自的種類() throws {
        // Given
        let month = makeLoaded(
            hasCampaigns: true,
            sections: [makeSection(kind: .YEAR_MONTH, subgroupKind: .DAY)]
        )
        let year = makeLoaded(
            hasCampaigns: true,
            sections: [makeSection(kind: .YEAR, subgroupKind: .MONTH)]
        )

        // When
        let monthly = CampaignListViewState(
            makeState(content: month, grouping: .MONTH),
            reader: reader
        )
        let yearly = CampaignListViewState(
            makeState(content: year, grouping: .YEAR),
            reader: reader
        )

        // Then
        let sectionStart = Date(timeIntervalSince1970: 1_775_001_600)
        let subgroupStart = Date(timeIntervalSince1970: 1_775_750_400)
        let dateContext = CampaignDateContext(
            referenceEpochMillis: 1_775_779_200_000,
            timeZone: try #require(TimeZone(identifier: "Asia/Taipei"))
        )
        let monthSection = CampaignDateSection(
            id: sectionStart,
            title: CampaignSectionTitle(kind: .yearMonth, date: sectionStart),
            subgroups: [
                CampaignSubgroup(
                    id: subgroupStart,
                    title: CampaignSectionTitle(kind: .day, date: subgroupStart),
                    campaigns: []
                ),
            ]
        )
        let yearSection = CampaignDateSection(
            id: sectionStart,
            title: CampaignSectionTitle(kind: .year, date: sectionStart),
            subgroups: [
                CampaignSubgroup(
                    id: subgroupStart,
                    title: CampaignSectionTitle(kind: .month, date: subgroupStart),
                    campaigns: []
                ),
            ]
        )
        #expect(monthly.grouping == .month)
        #expect(monthly.content == .sections([monthSection], dateContext: dateContext))
        #expect(yearly.grouping == .year)
        #expect(yearly.content == .sections([yearSection], dateContext: dateContext))
    }

    /// 驗證讀不懂的金額沒有值而不是 0，每個欄位各記一次紀錄
    @Test("讀不懂的金額沒有值並記下欄位名稱")
    func init_讀不懂的金額_沒有值並記下欄位名稱() {
        // Given
        let item = makeItem(receivables: "16,780", receivedAmount: "")

        // When
        let mapped = CampaignListItem(item, reader: reader)

        // Then
        #expect(mapped.figures != nil)
        #expect(mapped.figures?.receivables == nil)
        #expect(mapped.figures?.receivedAmount == nil)
        #expect(
            faults.events == [
                "開團清單的欄位讀不懂：campaigns.receivables",
                "開團清單的欄位讀不懂：campaigns.receivedAmount",
            ]
        )
    }

    /// 驗證讀不到訂單時仍列出開團，彙總沒有值，並標示讀取失敗
    @Test("讀不到訂單時列出開團但沒有彙總")
    func init_讀不到訂單_列出開團且沒有彙總() {
        // Given
        let item = Shared.CampaignListItem(
            id: "C1",
            name: "四月韓國團",
            status: .ONGOING,
            isSettled: false,
            openDateEpochMillis: 1_775_779_200_000,
            figures: nil
        )
        let section = Shared.CampaignSection(
            title: Shared.CampaignSectionTitle(kind: .DAY, dateEpochMillis: 1_775_750_400_000),
            subgroups: [Shared.CampaignSubgroup(title: nil, campaigns: [item])]
        )
        let content = makeLoaded(hasCampaigns: true, isOrderReadFailed: true, sections: [section])

        // When
        let viewState = CampaignListViewState(makeState(content: content), reader: reader)

        // Then
        let listed = campaigns(in: viewState)
        #expect(viewState.isOrderReadFailed)
        #expect(listed.map(\.name) == ["四月韓國團"])
        #expect(listed.allSatisfy { $0.figures == nil })
        #expect(faults.events == [])
    }

    /// 驗證狀態篩選、等待刪除的開團、通知與提醒的成功提示都對映，刪除確認帶入開團名稱
    @Test("篩選、刪除確認、通知與成功提示都對映")
    func init_篩選與確認與通知_逐一對映() {
        // Given
        let state = Shared.CampaignListState(
            content: Shared.CampaignListContent.Loading.shared,
            statusFilter: .ONGOING,
            grouping: .YEAR,
            deletionCandidate: Shared.CampaignDeletionCandidate(
                campaignId: "C1",
                name: "四月韓國團"
            ),
            notice: .DELETE_FAILED,
            reminderFeedback: Shared.CampaignReminderFeedback(sequence: 2, change: .UPDATED)
        )

        // When
        let viewState = CampaignListViewState(state, reader: reader)
        let plain = CampaignListViewState(
            makeState(content: Shared.CampaignListContent.Loading.shared),
            reader: reader
        )

        // Then
        #expect(
            viewState == .makeSample(
                content: .loading,
                statusFilter: .ongoing,
                grouping: .year,
                deletionCandidateName: "四月韓國團",
                notice: .deleteFailed,
                reminderFeedback: CampaignReminderFeedback(sequence: 2, change: .updated)
            )
        )
        #expect(
            viewState.confirmation
                == CampaignConfirmation(kind: .listDeletion, campaignName: "四月韓國團")
        )
        #expect(viewState.isPresentingModal)
        #expect(plain == .makeSample(content: .loading))
        #expect(plain.confirmation == nil)
        #expect(!plain.isPresentingModal)
    }
}

// MARK: - Nested Types

private extension CampaignListViewStateTests {

    /// 共用模組的開團型別所在的命名空間
    typealias Shared = SharedPresentation.campaigns
}

// MARK: - Private Method

private extension CampaignListViewStateTests {

    /// 建立指定內容的清單狀態，沒有篩選、確認與通知
    ///
    /// - Parameters:
    ///   - content: 清單內容
    ///   - grouping: 日期分組的單位
    /// - Returns: 共用模組的清單狀態
    func makeState(
        content: any Shared.CampaignListContent,
        grouping: Shared.CampaignGrouping = .DAY
    ) -> Shared.CampaignListState {
        Shared.CampaignListState(
            content: content,
            statusFilter: nil,
            grouping: grouping,
            deletionCandidate: nil,
            notice: nil,
            reminderFeedback: nil
        )
    }

    /// 建立讀完的清單內容，標題依據台北時間的同一個時刻
    ///
    /// - Parameters:
    ///   - hasCampaigns: 是否有任何開團
    ///   - isOrderReadFailed: 是否讀不到訂單
    ///   - sections: 日期區段
    ///   - timeZoneId: 分組採用的時區名稱
    /// - Returns: 讀完的清單內容
    func makeLoaded(
        hasCampaigns: Bool,
        isOrderReadFailed: Bool = false,
        sections: [Shared.CampaignSection] = [],
        timeZoneId: String = "Asia/Taipei"
    ) -> Shared.CampaignListContent.Loaded {
        Shared.CampaignListContent.Loaded(
            referenceEpochMillis: 1_775_779_200_000,
            timeZoneId: timeZoneId,
            hasCampaigns: hasCampaigns,
            isOrderReadFailed: isOrderReadFailed,
            sections: sections
        )
    }

    /// 建立有一個子標題群組、沒有開團的日期區段
    ///
    /// - Parameters:
    ///   - kind: 區段標題的種類
    ///   - subgroupKind: 子標題的種類
    /// - Returns: 共用模組的日期區段
    func makeSection(
        kind: Shared.CampaignSectionTitleKind,
        subgroupKind: Shared.CampaignSectionTitleKind
    ) -> Shared.CampaignSection {
        Shared.CampaignSection(
            title: Shared.CampaignSectionTitle(kind: kind, dateEpochMillis: 1_775_001_600_000),
            subgroups: [
                Shared.CampaignSubgroup(
                    title: Shared.CampaignSectionTitle(
                        kind: subgroupKind,
                        dateEpochMillis: 1_775_750_400_000
                    ),
                    campaigns: []
                ),
            ]
        )
    }

    /// 建立一個已結團的開團
    ///
    /// - Parameters:
    ///   - receivables: 應收金額的字串
    ///   - receivedAmount: 已收金額的字串
    /// - Returns: 共用模組的清單列
    func makeItem(
        receivables: String = "16780",
        receivedAmount: String = "11800.5"
    ) -> Shared.CampaignListItem {
        Shared.CampaignListItem(
            id: "C1",
            name: "四月韓國團",
            status: .CLOSED,
            isSettled: true,
            openDateEpochMillis: 1_775_779_200_000,
            figures: Shared.CampaignListFigures(
                orderCount: 3,
                receivables: receivables,
                receivedAmount: receivedAmount,
                receivedRatio: 0.7,
                arrivedCount: 1,
                expectedArrivalCount: 2,
                arrivalRatio: 0.5
            )
        )
    }

    /// 列出畫面上的所有開團
    ///
    /// - Parameter viewState: 清單畫面的值
    /// - Returns: 依顯示順序排列的開團，不是區段內容時為空
    func campaigns(in viewState: CampaignListViewState) -> [CampaignListItem] {
        guard case .sections(let sections, _) = viewState.content else {
            return []
        }
        return sections.flatMap(\.subgroups).flatMap(\.campaigns)
    }
}
