//
//  ParityDatedInputProtocol.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation

@testable import BuyLedger

/// 結果取決於現在時間或曆法的案例輸入，曆法一律是西曆
protocol ParityDatedInputProtocol {

    /// 當作現在的時間
    var nowEpochMillis: EpochMilliseconds { get }

    /// 時區的 IANA 名稱
    var timeZone: String { get }

    /// 每週的第一天，1 為週日、2 為週一
    var firstWeekday: Int { get }
}

// MARK: - Internal Method

extension ParityDatedInputProtocol {

    /// 建立案例指定時區與每週起點的西曆
    ///
    /// - Returns: 計算案例使用的曆法
    /// - Throws: 時區名稱不存在時拋出 `ParityFixtureError.invalidInput`
    func makeCalendar() throws(ParityFixtureError) -> Calendar {
        guard let timeZone = TimeZone(identifier: timeZone) else {
            throw .invalidInput(reason: "找不到時區「\(self.timeZone)」")
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.firstWeekday = firstWeekday
        return calendar
    }
}
