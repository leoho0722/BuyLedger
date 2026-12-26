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

    /// 這個版本要以哪一個資料庫為主
    var buildPrimaryStore = MigrationPrimaryStore.swiftData

    /// SwiftData 的資料庫是否正常開啟
    var isLegacyStoreAvailable = true

    /// 共用資料庫的開啟結果，還沒開啟時為 `.notOpened`
    var ledgerAccess = SharedLedgerAccess.notOpened

    /// 之前連續幾次在開啟或移開共用資料庫時終止，這次不可以再開啟
    var isLedgerSuspended = false

    /// 移開保留的份數還沒到上限，不必等使用者要求就能再移開
    var canMoveAsideAutomatically = true

    /// 共用資料庫的檔案是否沒有毀損，還沒檢查時為 `nil`
    var isLedgerIntact: Bool?

    /// SwiftData 的訂單筆數
    var legacyOrders = LegacyOrderCount.notCounted

    /// 這次判斷做過的步驟
    var attemptedSteps: Set<LaunchStep> = []

    /// 這次落地沒有完成的原因，還沒落地或已經完成時為 `nil`
    var landingBlockReason: LaunchBlockReason?

    /// 這次切換的結果，還沒切換時為 `nil`
    var switchOutcome: SwitchProcedure.Outcome?

    /// 是否由使用者要求重試；這時各種次數與保留份數的上限放行一次
    var isRetrying = false
}

// MARK: - Nested Types

extension LaunchFacts {

    /// 計算 SwiftData 訂單的結果
    enum LegacyOrderCount: Equatable, Sendable {

        /// 還沒計算
        case notCounted

        /// 讀不到
        case unreadable

        /// 已經算出筆數
        ///
        /// - Parameter count: 訂單筆數
        case counted(Int)
    }
}
