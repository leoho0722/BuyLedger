//
//  SharedDatabaseMarkers.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

/// 從共用資料庫讀到的移轉紀錄，沒有狀態檔，或之前推斷時讀不到時，用來推斷主要來源
enum SharedDatabaseMarkers: Equatable, Sendable {

    /// 沒有共用資料庫
    case missing

    /// 共用資料庫打不開或讀不出紀錄
    case unreadable

    /// 讀得到共用資料庫的紀錄
    ///
    /// - Parameters:
    ///   - switchedAt: 改用共用資料庫為主的時間，沒有切換過時為 `nil`
    ///   - landedAt: 改回以 SwiftData 為主的時間，沒有改回過時為 `nil`
    ///   - retirement: SwiftData 退役的紀錄，沒有退役時為 `nil`
    case readable(
        switchedAt: EpochMilliseconds?,
        landedAt: EpochMilliseconds?,
        retirement: LegacyStoreRetirement?
    )
}

// MARK: - Computed Properties

extension SharedDatabaseMarkers {

    /// 推斷共用資料庫是不是主要來源；無法確認時當成是，避免被當成可以覆寫
    var indicatesSharedPrimary: Bool {
        switch self {
        case .missing, .readable(switchedAt: nil, landedAt: _, retirement: _):
            false

        case .unreadable:
            true

        case .readable(let switchedAt?, let landedAt, retirement: _):
            // 時間相同時無法判斷先後，當成還沒改回
            landedAt.map { $0 <= switchedAt } ?? true
        }
    }
}
