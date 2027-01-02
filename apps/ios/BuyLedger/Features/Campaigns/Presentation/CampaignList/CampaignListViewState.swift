//
//  CampaignListViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 開團清單顯示的值，由共用模組的開團清單狀態對映
struct CampaignListViewState: SharedViewState, Sendable {

    // MARK: - Properties

    /// 讀取開團的結果與清單
    let content: Content

    /// 最近一次是否沒有取得可用的訂單；這時彙總是上一次讀到的，從來沒有讀到時清單列沒有彙總
    let isOrderReadFailed: Bool

    /// 只顯示這個狀態的開團；`nil` 時全部顯示
    let statusFilter: CampaignStatus?

    /// 日期分組的單位
    let grouping: CampaignGrouping

    /// 等待使用者確認刪除的開團名稱；沒有時為 `nil`
    let deletionCandidateName: String?

    /// 要告知使用者的事；沒有時為 `nil`
    let notice: CampaignNotice?

    /// 還沒顯示完的提醒成功提示；沒有時為 `nil`
    let reminderFeedback: CampaignReminderFeedback?
}

// MARK: - Init

extension CampaignListViewState {

    /// 由共用模組的開團清單狀態建立
    ///
    /// - Parameters:
    ///   - state: 共用模組的開團清單狀態
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ state: SharedPresentation.campaigns.CampaignListState, reader: SharedFieldReader) {
        let isOrderReadFailed: Bool
        if case .loaded(let loaded) = state.content.sealedType() {
            isOrderReadFailed = loaded.value.isOrderReadFailed
        } else {
            isOrderReadFailed = false
        }
        self.init(
            content: Content(state.content, reader: reader),
            isOrderReadFailed: isOrderReadFailed,
            statusFilter: state.statusFilter.map { CampaignStatus($0) },
            grouping: CampaignGrouping(state.grouping),
            deletionCandidateName: state.deletionCandidate?.name,
            notice: state.notice.map { CampaignNotice($0) },
            reminderFeedback: state.reminderFeedback.map { CampaignReminderFeedback($0) }
        )
    }
}

// MARK: - Nested Types

extension CampaignListViewState {

    /// 讀取開團的結果
    enum Content: Equatable, Sendable {

        /// 第一次讀取或重試中，還沒有內容
        case loading

        /// 還沒有任何內容可以顯示就失敗了
        case failed

        /// 讀完，但沒有任何開團
        case empty

        /// 有開團，但沒有符合狀態篩選的
        case filteredEmpty

        /// 有要顯示的開團
        ///
        /// - Parameters:
        ///   - sections: 由新到舊的日期區段
        ///   - dateContext: 標題依據的時間與日曆；系統不認得時區時為 `nil`
        case sections([CampaignDateSection], dateContext: CampaignDateContext?)
    }
}

extension CampaignListViewState.Content {

    /// 由共用模組的清單內容建立
    ///
    /// - Parameters:
    ///   - content: 共用模組的清單內容
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ content: any SharedPresentation.campaigns.CampaignListContent,
        reader: SharedFieldReader
    ) {
        switch content.sealedType() {
        case .loading:
            self = .loading

        case .failed:
            self = .failed

        case .loaded(let loaded):
            guard loaded.value.hasCampaigns else {
                self = .empty
                return
            }
            guard !loaded.value.sections.isEmpty else {
                self = .filteredEmpty
                return
            }
            self = .sections(
                loaded.value.sections.map { CampaignDateSection($0, reader: reader) },
                dateContext: reader.timeZone(loaded.value.timeZoneId, field: "timeZoneId").map {
                    CampaignDateContext(
                        referenceEpochMillis: loaded.value.referenceEpochMillis,
                        timeZone: $0
                    )
                }
            )
        }
    }
}

// MARK: - Computed Properties

extension CampaignListViewState {

    /// 等待使用者確認的操作；沒有時為 `nil`
    var confirmation: CampaignConfirmation? {
        deletionCandidateName.map { CampaignConfirmation(kind: .listDeletion, campaignName: $0) }
    }

    /// 刪除確認或通知其中一個正在呈現，或等表單關閉後呈現
    var isPresentingModal: Bool {
        deletionCandidateName != nil || notice != nil
    }

    #if DEBUG

    /// Preview 使用的固定清單，一個收單中與一個已結團的開團依日分組
    static var sample: CampaignListViewState {
        makeSample(items: CampaignListItem.samples)
    }

    #endif
}

// MARK: - Internal Method

#if DEBUG

extension CampaignListViewState {

    /// 建立 Preview、畫面快照與測試使用的固定內容，沒有指定的欄位和還沒有任何開團的清單相同
    ///
    /// - Parameters:
    ///   - content: 讀取開團的結果與清單
    ///   - isOrderReadFailed: 是否讀不到訂單
    ///   - statusFilter: 只顯示這個狀態的開團
    ///   - grouping: 日期分組的單位
    ///   - deletionCandidateName: 等待確認刪除的開團名稱
    ///   - notice: 要告知使用者的事
    ///   - reminderFeedback: 提醒的成功提示
    /// - Returns: 固定內容
    static func makeSample(
        content: Content = .empty,
        isOrderReadFailed: Bool = false,
        statusFilter: CampaignStatus? = nil,
        grouping: CampaignGrouping = .day,
        deletionCandidateName: String? = nil,
        notice: CampaignNotice? = nil,
        reminderFeedback: CampaignReminderFeedback? = nil
    ) -> CampaignListViewState {
        CampaignListViewState(
            content: content,
            isOrderReadFailed: isOrderReadFailed,
            statusFilter: statusFilter,
            grouping: grouping,
            deletionCandidateName: deletionCandidateName,
            notice: notice,
            reminderFeedback: reminderFeedback
        )
    }

    /// 建立列出指定開團的固定內容，每個開團各自一個區段，現在時間是第一個開團的開團日期
    ///
    /// - Parameters:
    ///   - items: 要顯示的開團，由新到舊
    ///   - isOrderReadFailed: 是否讀不到訂單
    ///   - grouping: 日期分組的單位；區段標題只區分年與日
    /// - Returns: 固定內容
    static func makeSample(
        items: [CampaignListItem],
        isOrderReadFailed: Bool = false,
        grouping: CampaignGrouping = .day
    ) -> CampaignListViewState {
        let sections = items.map { item in
            CampaignDateSection(
                id: item.openDate,
                title: CampaignSectionTitle(
                    kind: grouping == .year ? .year : .day,
                    date: item.openDate
                ),
                subgroups: [
                    CampaignSubgroup(id: item.openDate, title: nil, campaigns: [item]),
                ]
            )
        }
        let dateContext = items.first.map {
            CampaignDateContext(now: $0.openDate, calendar: Calendar(identifier: .gregorian))
        }
        return makeSample(
            content: .sections(sections, dateContext: dateContext),
            isOrderReadFailed: isOrderReadFailed,
            grouping: grouping
        )
    }
}

#endif
