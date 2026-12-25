//
//  LandingFailure.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedMigration

/// 落地 (把共用資料庫的資料寫回 SwiftData) 沒有完成的原因
enum LandingFailure: Codable, Hashable, Sendable {

    /// 之前幾次都在完成之前終止
    case interrupted

    /// 寫回兩次之後，兩邊的內容仍然不同
    case notEqual

    /// 其他資料都寫回了，但有照片在兩個資料庫都找不到
    ///
    /// - Parameter orderIDs: 缺少照片的訂單編號，依編號排序
    case photosMissing(orderIDs: [String])

    /// 讀取、備份或寫入失敗，原因只留在 log
    case failed
}

// MARK: - Nested Types

private extension LandingFailure {

    /// 記在共用資料庫的代碼，不可以改名
    enum Code: String {

        /// 寫回兩次之後仍然不同
        case notEqual

        /// 有照片在兩個資料庫都找不到
        case photosMissing

        /// 讀取、備份或寫入失敗
        case failed
    }
}

// MARK: - Init

extension LandingFailure {

    /// 由共用資料庫記下的原因還原
    ///
    /// - Parameter stop: 上一次停下的原因；不認得代碼時結果是 `nil`
    init?(_ stop: SharedMigration.LandingStop) {
        switch Code(rawValue: stop.code) {
        case .notEqual:
            self = .notEqual

        case .photosMissing:
            self = .photosMissing(orderIDs: stop.orderIds)

        case .failed:
            self = .failed

        case nil:
            return nil
        }
    }
}

// MARK: - Computed Properties

extension LandingFailure {

    /// 要記進共用資料庫的原因；執行到一半就終止時來不及記錄，沒有對應的值
    var sharedStop: SharedMigration.LandingStop? {
        switch self {
        case .interrupted:
            nil

        case .notEqual:
            SharedMigration.LandingStop(code: Code.notEqual.rawValue, orderIds: [])

        case .photosMissing(let orderIDs):
            SharedMigration.LandingStop(code: Code.photosMissing.rawValue, orderIds: orderIDs)

        case .failed:
            SharedMigration.LandingStop(code: Code.failed.rawValue, orderIds: [])
        }
    }
}
