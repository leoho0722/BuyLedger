//
//  SnapshotTestData.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/3.
//

import Foundation

/// 快照測試共用的開團日期
enum SnapshotTestData {}

// MARK: - Internal Method

extension SnapshotTestData {

    /// 取得距固定現在時間指定天數的正午時間，以免時區換算後跨日
    ///
    /// - Parameter days: 距離固定現在時間的天數，負數代表之後
    /// - Returns: 對應日期的正午時間
    static func campaignDate(daysAgo days: Int) -> Date {
        // UTC 沒有日光節約時間，每一天都是 86,400 秒
        let offset = TimeInterval(12 * 3_600 - days * 86_400)
        return TestEnvironment.fixedNow.addingTimeInterval(offset)
    }
}
