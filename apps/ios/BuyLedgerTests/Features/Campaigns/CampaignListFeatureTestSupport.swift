//
//  CampaignListFeatureTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/2.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// 提供開團列表測試共用的狀態與行事曆建立操作
enum CampaignListFeatureTestSupport {}

// MARK: - Internal Method

extension CampaignListFeatureTestSupport {

    /// 以給定的開團與訂單建立列表狀態，兩者都以唯讀共享引用提供
    ///
    /// - Parameters:
    ///   - campaigns: 初始開團清單
    ///   - orders: 初始訂單投影
    ///   - grouping: 日期分組粒度
    ///   - statusFilter: 所選狀態；`nil` 表示全部
    ///   - calendar: 日期脈絡使用的行事曆；`nil` 時不設日期脈絡，傳入時以固定的現在時間記錄
    /// - Returns: 尚未載入的列表狀態
    static func makeState(
        campaigns: [Campaign] = [],
        orders: [LedgerOrder] = [],
        grouping: CampaignGrouping = .day,
        statusFilter: CampaignStatus? = nil,
        calendar: Calendar? = nil
    ) -> CampaignListFeature.State {
        var state = CampaignListFeature.State(
            campaigns: SharedReader(value: campaigns),
            orders: SharedReader(value: orders)
        )
        state.grouping = grouping
        state.statusFilter = statusFilter
        if let calendar {
            // 2026-04-30 00:00:00 UTC
            state.dateContext = CampaignDateContext(
                now: Date(timeIntervalSince1970: 1_777_507_200),
                calendar: calendar
            )
        }
        return state
    }

    /// 建立固定與 UTC 時差的西曆
    ///
    /// - Parameter secondsFromGMT: 與 UTC 相差的秒數
    /// - Returns: 使用該時區的西曆
    /// - Throws: 該時差無法建立時區時由 `#require` 丟出測試斷言錯誤
    static func makeCalendar(secondsFromGMT: Int) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: secondsFromGMT))
        return calendar
    }
}
