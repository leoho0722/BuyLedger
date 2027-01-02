//
//  LaunchConditions.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 決定啟動下一步的條件：看到的狀況、做過的步驟與使用者放行的例外
struct LaunchConditions: Equatable, Sendable {

    // MARK: - Properties

    /// 狀態檔的讀取結果
    var stateAccess: MigrationStateStore.Access

    /// SwiftData 資料庫的狀況
    var legacyStore = LegacyStoreAccess.missing

    /// 共用資料庫的開啟結果，還沒開啟時為 `.notOpened`
    var ledgerAccess = SharedLedgerAccess.notOpened

    /// 是否還留著之前的版本寫回 SwiftData 時記下的序號
    var hasWriteBackRecord = false

    /// 之前連續幾次在開啟或移開共用資料庫時終止，這次不可以再開啟
    var isLedgerSuspended = false

    /// 移開保留的份數還沒到上限，不必等使用者要求就能再移開
    var canMoveAsideAutomatically = true

    /// 共用資料庫檔案的檢查結果
    var ledgerIntegrity = LedgerIntegrity.unchecked

    /// SwiftData 的訂單筆數
    var legacyOrders = LegacyOrderCount.notCounted

    /// 這次判斷做過的步驟
    var attemptedSteps: Set<LaunchStep> = []

    /// 這次切換的結果，還沒切換時為 `nil`
    var switchOutcome: SwitchProcedure.Outcome?

    /// 使用者選了處置之後放行一次的事，自動的啟動沒有任何一項
    var allowances = LaunchAllowances()
}

// MARK: - Nested Types

extension LaunchConditions {

    /// 檢查共用資料庫檔案的結果
    enum LedgerIntegrity: Equatable, Sendable {

        /// 還沒檢查
        case unchecked

        /// 沒有毀損
        case intact

        /// 已經毀損
        case damaged

        /// 這次沒有檢查完，不知道有沒有毀損
        case notCompleted
    }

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

// MARK: - Computed Properties

extension LaunchConditions {

    /// 之前一直在開啟時終止，而且這次還沒有開啟成功
    var isLedgerAvoided: Bool {
        isLedgerSuspended && ledgerAccess == .notOpened
    }

    /// 現在可不可以開啟共用資料庫
    var canOpenLedger: Bool {
        !isLedgerSuspended || allowances.canTouchSuspendedLedger
    }

    /// 現在可不可以再移開一份共用資料庫
    var canMoveAside: Bool {
        canMoveAsideAutomatically || allowances.canMoveAsidePastLimit
    }
}

extension LaunchConditions.LegacyOrderCount {

    /// 算出的筆數，還沒計算或讀不到時為 `nil`
    var count: Int? {
        guard case .counted(let count) = self else {
            return nil
        }
        return count
    }
}
