//
//  SharedDatabaseMarkers.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

/// 從共用資料庫讀到的移轉紀錄，沒有狀態檔時用來推斷主要來源
enum SharedDatabaseMarkers: Equatable, Sendable {

    /// 沒有共用資料庫
    case missing

    /// 共用資料庫打不開或讀不出紀錄
    case unreadable

    /// 讀得到共用資料庫的紀錄
    ///
    /// - Parameters:
    ///   - switchedAt: 改用共用資料庫為主的時間，沒有切換過時為 `nil`
    ///   - landedAt: 資料寫回 SwiftData 的時間，沒有寫回過時為 `nil`
    case readable(switchedAt: EpochMilliseconds?, landedAt: EpochMilliseconds?)
}
