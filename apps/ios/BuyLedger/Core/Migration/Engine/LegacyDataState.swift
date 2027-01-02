//
//  LegacyDataState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 裝置上 SwiftData 資料的狀態
enum LegacyDataState: Equatable, Sendable {

    /// 沒有舊資料
    case absent

    /// 還沒匯入
    case pendingImport

    /// 已經匯入
    case imported
}
