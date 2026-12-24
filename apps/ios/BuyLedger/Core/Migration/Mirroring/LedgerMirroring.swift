//
//  LedgerMirroring.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import ComposableArchitecture

/// 三個資料庫 Service 在第二個資料庫重做寫入時共用的部分
struct LedgerMirroring: Sendable {

    // MARK: - Properties

    /// 依序執行寫入
    let coordinator: LedgerWriteCoordinator

    /// 共用模組的物件，用來取得第二個資料庫的入口
    let environment: KotlinReference<SharedEnvironment>

    /// 記錄一次重做的結果
    let recordWrite: RecordWrite
}

// MARK: - Nested Types

extension LedgerMirroring {

    /// 記錄一次重做的結果；和主要來源不同或結果不明時，另外要求比對
    typealias RecordWrite = @Sendable (
        _ operationName: String,
        _ outcome: MirroredWriteOutcome
    ) async -> Void
}

/// `LedgerMirroring` 的依賴；需要狀態檔與共用容器，沒有合理的預設值，由 App 啟動時注入
enum LedgerMirroringKey: DependencyKey {

    /// 沒有注入時為 `nil`，這時只寫 SwiftData
    static var liveValue: LedgerMirroring? { nil }
}

// MARK: - DependencyValues

extension DependencyValues {

    /// 在共用資料庫重做寫入的方式，沒有注入時為 `nil`
    var ledgerMirroring: LedgerMirroring? {
        get { self[LedgerMirroringKey.self] }
        set { self[LedgerMirroringKey.self] = newValue }
    }
}
