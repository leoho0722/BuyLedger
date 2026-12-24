//
//  LandingFailure.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 落地 (把共用資料庫的資料寫回 SwiftData) 沒有完成的原因
enum LandingFailure: Hashable, Sendable {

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
