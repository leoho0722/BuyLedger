//
//  SharedLedgerAccess.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 開啟共用資料庫並讀取遷移狀態的結果
enum SharedLedgerAccess: Equatable, Sendable {

    /// 還沒有共用資料庫
    case missing

    /// 已開啟，也讀出遷移狀態
    ///
    /// - Parameter status: 共用資料庫記錄的遷移狀態
    case readable(SharedLedgerStatus)

    /// 檔案存在但打不開，或由較新版本的 App 寫入
    case unopenable

    /// 已開啟，但讀不出遷移狀態
    case unreadable
}

// MARK: - Computed Properties

extension SharedLedgerAccess {

    /// 共用資料庫記錄的遷移狀態，沒有讀出時為 `nil`
    var status: SharedLedgerStatus? {
        guard case .readable(let status) = self else {
            return nil
        }
        return status
    }

    /// 資料庫是否已經開啟，開啟之後就可能有畫面在使用
    var isOpen: Bool {
        switch self {
        case .readable, .unreadable:
            true

        case .missing, .unopenable:
            false
        }
    }

    /// 檔案存在但不能使用，要移開後重新匯入
    var isBroken: Bool {
        switch self {
        case .unopenable, .unreadable:
            true

        case .missing, .readable:
            false
        }
    }

    /// 沒有狀態檔時用來推斷主要來源的紀錄
    var markers: SharedDatabaseMarkers {
        switch self {
        case .missing:
            .missing

        case .readable(let status):
            .readable(switchedAt: status.switchedAt, landedAt: status.landedAt)

        case .unopenable, .unreadable:
            .unreadable
        }
    }
}
