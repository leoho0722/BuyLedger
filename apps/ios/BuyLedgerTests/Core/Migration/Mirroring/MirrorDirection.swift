//
//  MirrorDirection.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

@testable import BuyLedger

/// 以哪一個資料庫為主，讓同一個測試的兩個方向各跑一次
enum MirrorDirection: CaseIterable, Sendable {

    /// 切換之前：以 SwiftData 為主
    case beforeSwitch

    /// 切換之後：以共用資料庫為主
    case afterSwitch
}

// MARK: - Computed Properties

extension MirrorDirection {

    /// 作為主要來源的資料庫
    var primaryStore: MigrationPrimaryStore {
        switch self {
        case .beforeSwitch:
            return .swiftData

        case .afterSwitch:
            return .shared
        }
    }

    /// 兩個資料庫在事件紀錄裡的名稱，主要來源在前
    var storeNames: [String] {
        switch self {
        case .beforeSwitch:
            return ["SwiftData", "共用"]

        case .afterSwitch:
            return ["共用", "SwiftData"]
        }
    }
}
