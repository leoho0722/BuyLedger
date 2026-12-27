//
//  MirroredReadOutcome.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 同一個讀取在兩個資料庫的結果是否相同
enum MirroredReadOutcome: Equatable, Sendable {

    /// 兩邊相同
    case same

    /// 兩邊的結果不同，包含共用資料庫讀取失敗
    ///
    /// - Parameter difference: 不同的地方
    case different(ReturnedContentDifference)

    /// 不能確定讀取的結果，例如等待途中被取消
    case unknown
}
