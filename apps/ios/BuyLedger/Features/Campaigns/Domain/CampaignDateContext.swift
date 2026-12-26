//
//  CampaignDateContext.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/2.
//

import Foundation

/// 計算開團清單時記錄的時間與行事曆，供區段標題判斷「今天」「昨天」
struct CampaignDateContext: Equatable, Sendable {

    // MARK: - Properties

    /// 區段標題依據的時間
    let now: Date

    /// 行事曆 (含時區)，與日期分桶使用同一個時區
    let calendar: Calendar
}

// MARK: - Init

extension CampaignDateContext {

    /// 由共用模組交出的時間與時區建立，日期一律以西曆分組與顯示
    ///
    /// - Parameters:
    ///   - referenceEpochMillis: 區段標題依據的時間 (Unix 毫秒)
    ///   - timeZone: 分組採用的時區
    init(referenceEpochMillis: Int64, timeZone: TimeZone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.init(now: EpochMilliseconds(referenceEpochMillis).date, calendar: calendar)
    }
}
