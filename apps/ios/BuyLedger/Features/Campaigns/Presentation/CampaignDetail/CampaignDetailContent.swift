//
//  CampaignDetailContent.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/2.
//

import BuyLedgerSharedPresentation
import Foundation

/// 詳情頁顯示的開團資訊、結算與分貨
struct CampaignDetailContent: Equatable, Sendable {

    // MARK: - Properties

    /// 開團名稱
    let name: String

    /// 是否仍在收單
    let status: CampaignStatus

    /// 是否已結團
    let isSettled: Bool

    /// 開團日期
    let openDate: Date

    /// 結單日期；持續收單時為 `nil`
    let closeDate: Date?

    /// 結團日期；尚未結團時為 `nil`
    let settledDate: Date?

    /// 備註；沒有時是空字串
    let notes: String

    /// 訂購提醒的時間；沒有提醒時為 `nil`
    let reminderTimestamp: Date?

    /// 最近一次是否沒有取得可用的訂單；這時結算與分貨是上一次讀到的
    let isOrderReadFailed: Bool

    /// 結算與分貨；從來沒有讀到訂單時為 `nil`
    let figures: CampaignDetailFigures?
}

// MARK: - Init

extension CampaignDetailContent {

    /// 由共用模組的詳情內容建立
    ///
    /// - Parameters:
    ///   - content: 共用模組的詳情內容
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ content: SharedPresentation.campaigns.CampaignDetailContent.Loaded,
        reader: SharedFieldReader
    ) {
        self.init(
            name: content.name,
            status: CampaignStatus(content.status),
            isSettled: content.isSettled,
            openDate: EpochMilliseconds(content.openDateEpochMillis).date,
            closeDate: content.closeDateEpochMillis.map { EpochMilliseconds($0).date },
            settledDate: content.settledDateEpochMillis.map { EpochMilliseconds($0).date },
            notes: content.notes,
            reminderTimestamp: content.reminderEpochMillis.map { EpochMilliseconds($0).date },
            isOrderReadFailed: content.isOrderReadFailed,
            figures: content.figures.map { CampaignDetailFigures($0, reader: reader) }
        )
    }
}

// MARK: - Computed Properties

extension CampaignDetailContent {

    /// 結團選單項目的標題；已結團的開團顯示已結團
    var settleActionTitle: LocalizedStringResource {
        isSettled ? "campaigns.list.label.settled" : "campaigns.detail.label.campaignSettlement"
    }

    #if DEBUG

    /// Preview 使用的固定內容，一位客戶已收款、一位待收款
    static var sample: CampaignDetailContent {
        CampaignDetailContent(
            name: "四月韓國團",
            status: .ongoing,
            isSettled: false,
            openDate: Date(timeIntervalSince1970: 1_775_779_200),
            closeDate: Date(timeIntervalSince1970: 1_777_507_200),
            settledDate: nil,
            notes: "美妝與服飾為主，集運倉收滿即出。",
            reminderTimestamp: nil,
            isOrderReadFailed: false,
            figures: .sample
        )
    }

    #endif
}

// MARK: - Internal Method

#if DEBUG

extension CampaignDetailContent {

    /// 建立訂單讀取失敗時的固定內容，供 Preview、畫面快照與測試使用
    ///
    /// - Parameter figures: 上一次讀到的結算與分貨；從來沒有讀到時為 `nil`
    /// - Returns: 標示訂單讀取失敗的開團
    static func makeSampleOrderReadFailed(
        figures: CampaignDetailFigures?
    ) -> CampaignDetailContent {
        let content = sample
        return CampaignDetailContent(
            name: content.name,
            status: content.status,
            isSettled: content.isSettled,
            openDate: content.openDate,
            closeDate: content.closeDate,
            settledDate: content.settledDate,
            notes: content.notes,
            reminderTimestamp: content.reminderTimestamp,
            isOrderReadFailed: true,
            figures: figures
        )
    }
}

#endif
