//
//  LegacyStoreSummary.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 阻擋畫面說明 SwiftData 資料庫的內容；決定顯示哪些筆數，以及處置之後會發生什麼事
enum LegacyStoreSummary: Codable, Hashable, Sendable {

    /// 裝置上沒有 SwiftData 資料庫
    case missing

    /// 還沒有退役，之後會匯入
    ///
    /// - Parameter orderCount: 訂單筆數，讀不到或這次啟動沒有開啟時為 `nil`
    case pending(orderCount: Int?)

    /// 已經退役，只在使用者要求時才再匯入；不為了計算筆數而開啟
    ///
    /// - Parameters:
    ///   - dataThrough: 資料截至什麼時候
    ///   - isStored: 資料庫檔案是否還在
    case retired(dataThrough: EpochMilliseconds, isStored: Bool)
}
