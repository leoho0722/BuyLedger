//
//  LegacyDataState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities

/// 裝置上 SwiftData 資料的狀態，決定設定頁有沒有資料遷移狀態頁的入口
enum LegacyDataState: Equatable, Sendable {

    /// 沒有舊資料
    case absent

    /// 還沒匯入
    case pendingImport

    /// 已經匯入
    case imported
}

// MARK: - Init

extension LegacyDataState {

    /// 由共用模組的狀態建立
    ///
    /// - Parameter state: 共用模組的狀態
    init(_ state: SharedCapabilities.LegacyDataState) {
        switch state {
        case .ABSENT:
            self = .absent

        case .PENDING_IMPORT:
            self = .pendingImport

        case .IMPORTED:
            self = .imported
        }
    }
}

// MARK: - Computed Properties

extension LegacyDataState {

    /// 交給共用模組的狀態
    var sharedState: SharedCapabilities.LegacyDataState {
        switch self {
        case .absent:
            .ABSENT

        case .pendingImport:
            .PENDING_IMPORT

        case .imported:
            .IMPORTED
        }
    }
}
