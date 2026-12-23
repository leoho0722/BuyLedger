//
//  ParityCampaign.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation

@testable import BuyLedger

/// 對照檔內的開團，欄位名與 `Campaign` 相同，日期為毫秒
struct ParityCampaign: Codable, Sendable {

    // MARK: - Properties

    /// 開團識別碼
    var id: String

    /// 開團名稱
    var name = "Spring"

    /// 開團日期
    var openDateEpochMillis: EpochMilliseconds = "2026-04-01T00:00:00.000+08:00"

    /// 結單日期；未設定時為缺值
    @ExplicitNull var closeDateEpochMillis: EpochMilliseconds? = nil

    /// 收單狀態
    var status = CampaignStatus.ongoing

    /// 結團日期；尚未結團時為缺值
    @ExplicitNull var settledDateEpochMillis: EpochMilliseconds? = nil

    /// 開團備註
    var notes = ""
}

// MARK: - Computed Properties

extension ParityCampaign {

    /// 還原成公式使用的開團
    var campaign: Campaign {
        Campaign(
            id: id,
            name: name,
            openDate: openDateEpochMillis.date,
            closeDate: closeDateEpochMillis?.date,
            status: status,
            settledDate: settledDateEpochMillis?.date,
            notes: notes
        )
    }
}
