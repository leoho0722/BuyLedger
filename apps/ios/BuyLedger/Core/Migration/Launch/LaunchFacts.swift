//
//  LaunchFacts.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 啟動時看到的狀況，由 `LaunchDecision` 決定下一步
struct LaunchFacts: Equatable, Sendable {

    // MARK: - Properties

    /// 狀態檔的讀取結果
    var stateAccess: MigrationStateStore.Access

    /// 共用資料庫的開啟結果，還沒開啟時為 `.notOpened`
    var ledgerAccess = SharedLedgerAccess.notOpened

    /// 之前連續幾次在開啟或移開共用資料庫時終止，這次不可以再開啟
    var isLedgerSuspended = false

    /// 移開保留的份數還沒到上限，不必等使用者要求就能再移開
    var canMoveAsideAutomatically = true

    /// 兩個資料庫的檢查結果，還沒檢查時為 `nil`
    var inspection: Inspection?

    /// 這次判斷做過的步驟
    var attemptedSteps: Set<LaunchStep> = []

    /// 這次落地沒有完成的原因，還沒落地或已經完成時為 `nil`
    var landingBlockReason: LaunchBlockReason?

    /// 是否由使用者要求重試，這時不看落地已經試過幾次
    var isRetrying = false
}

// MARK: - Nested Types

extension LaunchFacts {

    /// 落地之前對兩個資料庫的檢查結果
    struct Inspection: Equatable, Sendable {

        /// 共用資料庫的檔案是否沒有毀損
        let isLedgerIntact: Bool

        /// SwiftData 的訂單筆數，讀不到時為 `nil`
        let legacyOrderCount: Int?
    }
}
