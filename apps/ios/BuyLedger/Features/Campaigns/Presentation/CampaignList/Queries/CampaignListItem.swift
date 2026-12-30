//
//  CampaignListItem.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 開團清單的一個開團
struct CampaignListItem: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 開團識別值
    let id: Campaign.ID

    /// 開團名稱
    let name: String

    /// 是否仍在收單
    let status: CampaignStatus

    /// 是否已結團
    let isSettled: Bool

    /// 開團日期
    let openDate: Date

    /// 歸屬訂單的彙總；從來沒有讀到訂單，或讀到訂單之後才建立時為 `nil`
    let figures: CampaignListFigures?
}

// MARK: - Init

extension CampaignListItem {

    /// 由共用模組的清單列建立
    ///
    /// - Parameters:
    ///   - item: 共用模組的清單列
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ item: SharedPresentation.campaigns.CampaignListItem, reader: SharedFieldReader) {
        self.init(
            id: item.id,
            name: item.name,
            status: CampaignStatus(item.status),
            isSettled: item.isSettled,
            openDate: EpochMilliseconds(item.openDateEpochMillis).date,
            figures: item.figures.map { CampaignListFigures($0, reader: reader) }
        )
    }
}

// MARK: - Computed Properties

#if DEBUG

extension CampaignListItem {

    /// Preview 使用的固定開團，一個收單中、一個已結團
    static var samples: [Self] {
        [
            CampaignListItem(
                id: "CMP-SAMPLE-KR-APR",
                name: "四月韓國團",
                status: .ongoing,
                isSettled: false,
                openDate: Date(timeIntervalSince1970: 1_775_779_200),
                figures: CampaignListFigures(
                    orderCount: 3,
                    receivables: 16_780,
                    receivedAmount: 11_800,
                    receivedRatio: 0.7,
                    arrivedCount: 1,
                    expectedArrivalCount: 3,
                    arrivalRatio: 0.33
                )
            ),
            CampaignListItem(
                id: "CMP-SAMPLE-JP-MAR",
                name: "三月日本團",
                status: .closed,
                isSettled: true,
                openDate: Date(timeIntervalSince1970: 1_772_323_200),
                figures: CampaignListFigures(
                    orderCount: 2,
                    receivables: 9_600,
                    receivedAmount: 9_600,
                    receivedRatio: 1,
                    arrivedCount: 2,
                    expectedArrivalCount: 2,
                    arrivalRatio: 1
                )
            ),
        ]
    }
}

// MARK: - Internal Method

extension CampaignListItem {

    /// 建立讀不到訂單時的同一個開團，供 Preview、畫面快照與測試使用
    ///
    /// - Returns: 沒有彙總的開團
    func removingFigures() -> CampaignListItem {
        CampaignListItem(
            id: id,
            name: name,
            status: status,
            isSettled: isSettled,
            openDate: openDate,
            figures: nil
        )
    }
}

#endif
