//
//  ComparisonOutcome.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedMigration

/// 一次比對的結果；決定要加哪個次數，也決定要不要重建共用資料庫，原始值用在遙測
enum ComparisonOutcome: String, CaseIterable, Sendable {

    /// 兩邊相同
    case matched

    /// 資料相同，但寫入或讀取的結果不同
    case resultMismatched

    /// 資料不同
    case mismatched

    /// 資料不同，而且有寫入沒有重做
    case queueLost

    /// SwiftData 沒有訂單，共用資料庫卻有
    case legacyStoreEmpty
}

// MARK: - Init

extension ComparisonOutcome {

    /// 兩邊都讀得到訂單時，依比對之前的疑點與兩邊是否相同決定結果
    ///
    /// - Parameters:
    ///   - suspicion: 比對之前兩邊可能不同的原因
    ///   - isDataEqual: 每一筆紀錄與照片是否都相同
    ///   - areResultsEqual: 金額合計與讀取的結果是否都相同；資料不同時不影響結果
    init(
        suspicion: MirrorSequenceTracker.Suspicion?,
        isDataEqual: Bool,
        areResultsEqual: Bool
    ) {
        guard isDataEqual else {
            self = suspicion == .lostWrites ? .queueLost : .mismatched
            return
        }
        self = suspicion == .difference || !areResultsEqual ? .resultMismatched : .matched
    }

    /// 由共用模組記錄的結果轉換
    ///
    /// - Parameter outcome: 共用模組記錄的結果
    init(_ outcome: SharedMigration.ComparisonOutcome) {
        switch outcome {
        case .MATCHED:
            self = .matched

        case .RESULT_MISMATCHED:
            self = .resultMismatched

        case .MISMATCHED:
            self = .mismatched

        case .QUEUE_LOST:
            self = .queueLost

        case .LEGACY_STORE_EMPTY:
            self = .legacyStoreEmpty
        }
    }
}

// MARK: - Computed Properties

extension ComparisonOutcome {

    /// 兩邊的紀錄或照片不同；SwiftData 沒有訂單時由使用者決定，不算在內
    var isDataDifferent: Bool {
        switch self {
        case .mismatched, .queueLost:
            true

        case .matched, .resultMismatched, .legacyStoreEmpty:
            false
        }
    }

    /// 交給共用模組記錄的結果
    var sharedOutcome: SharedMigration.ComparisonOutcome {
        switch self {
        case .matched:
            .MATCHED

        case .resultMismatched:
            .RESULT_MISMATCHED

        case .mismatched:
            .MISMATCHED

        case .queueLost:
            .QUEUE_LOST

        case .legacyStoreEmpty:
            .LEGACY_STORE_EMPTY
        }
    }
}
