//
//  LegacyCampaign.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

/// 讀出的一筆開團，狀態保留紀錄存的原始字串
struct LegacyCampaign: Equatable, Sendable {

    // MARK: - Properties

    /// 開團識別值
    var id: String

    /// 開團名稱
    var name: String

    /// 開團日期
    var openDate: Date

    /// 結單日期；未設定時為 `nil`
    var closeDate: Date?

    /// 開團狀態的原始字串
    var statusRaw: String

    /// 結團日期；尚未結團時為 `nil`
    var settledDate: Date?

    /// 開團備註
    var notes: String
}

// MARK: - Init

extension LegacyCampaign {

    /// 由紀錄轉換，寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter record: 開團紀錄
    init(_ record: CampaignRecord) {
        id = record.id
        name = record.name
        openDate = record.openDate
        closeDate = record.closeDate
        statusRaw = record.statusRaw
        settledDate = record.settledDate
        notes = record.notes
    }
}
