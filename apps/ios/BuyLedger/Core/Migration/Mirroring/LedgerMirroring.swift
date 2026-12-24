//
//  LedgerMirroring.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import ComposableArchitecture

/// 三個資料庫 Service 依主要來源讀寫，並在另一個資料庫重做寫入時共用的部分
struct LedgerMirroring: Sendable {

    // MARK: - Properties

    /// 依序執行寫入
    let coordinator: LedgerWriteCoordinator

    /// 共用模組的物件，用來取得共用資料庫的入口
    let environment: KotlinReference<SharedEnvironment>

    /// 記錄一次重做的結果
    let recordWrite: RecordWrite

    /// 讀不出一筆訂單的照片時，要求由另一個資料庫補回
    let requestPhotoRepair: RequestPhotoRepair
}

// MARK: - Nested Types

extension LedgerMirroring {

    /// 記錄一次重做的結果；和主要來源不同或結果不明時，另外要求比對
    typealias RecordWrite = @Sendable (
        _ operationName: String,
        _ outcome: MirroredWriteOutcome
    ) async -> Void

    /// 要求讀過照片內容再比對一次，兩邊都沒有的照片已經記下，不用再要求
    typealias RequestPhotoRepair = @Sendable (_ orderID: LedgerOrder.ID) async -> Void
}

/// `LedgerMirroring` 的依賴；需要狀態檔與共用容器，沒有合理的預設值，由 App 啟動時注入
enum LedgerMirroringKey: DependencyKey {

    /// 沒有注入時為 `nil`：三個資料庫 Service 會中止 App，幣別快取改用 SwiftData 的那一份
    static var liveValue: LedgerMirroring? { nil }
}

// MARK: - DependencyValues

extension DependencyValues {

    /// 依主要來源讀寫，並在另一個資料庫重做寫入的方式；沒有注入時的行為見 `LedgerMirroringKey`
    var ledgerMirroring: LedgerMirroring? {
        get { self[LedgerMirroringKey.self] }
        set { self[LedgerMirroringKey.self] = newValue }
    }
}
