//
//  CampaignSectionTitle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/2.
//

import BuyLedgerSharedPresentation
import Foundation

/// 開團列表區段與子群組的標題內容，畫面再依現在時間與 locale 格式化成文字
struct CampaignSectionTitle: Equatable, Sendable {

    // MARK: - Properties

    /// 標題顯示到哪一個單位
    let kind: Kind

    /// `kind` 指定的單位開始的時刻
    let date: Date
}

// MARK: - Init

extension CampaignSectionTitle {

    /// 由共用模組的標題建立
    ///
    /// 列出每種標題、沒有 `default`，共用模組新增種類時編譯失敗
    ///
    /// - Parameter title: 共用模組的標題
    init(_ title: SharedPresentation.campaigns.CampaignSectionTitle) {
        let date = EpochMilliseconds(title.dateEpochMillis).date
        switch title.kind {
        case .DAY:
            self.init(kind: .day, date: date)

        case .YEAR_MONTH:
            self.init(kind: .yearMonth, date: date)

        case .YEAR:
            self.init(kind: .year, date: date)

        case .MONTH:
            self.init(kind: .month, date: date)
        }
    }
}

// MARK: - Nested Types

extension CampaignSectionTitle {

    /// 標題的種類
    enum Kind: Equatable, Sendable {

        /// 以日為單位的標題，與現在同一天或前一天時呈現為相對日期
        case day

        /// 以月為單位的頂層標題，顯示年與月
        case yearMonth

        /// 以年為單位的頂層標題，只顯示年
        case year

        /// 年分組下的子標題，只顯示月份
        case month
    }
}
