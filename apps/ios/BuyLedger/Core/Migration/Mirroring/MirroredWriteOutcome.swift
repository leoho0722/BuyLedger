//
//  MirroredWriteOutcome.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 在第二個資料庫重做一次寫入的結果
enum MirroredWriteOutcome: Equatable, Sendable {

    /// 和主要來源相同
    case same

    /// 和主要來源不同，包含重做失敗
    ///
    /// - Parameter difference: 不同的地方
    case different(ReturnedContentDifference)

    /// 不知道有沒有寫進去，例如等待途中被取消
    case unknown
}
