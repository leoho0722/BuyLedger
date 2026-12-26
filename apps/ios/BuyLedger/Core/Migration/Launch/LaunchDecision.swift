//
//  LaunchDecision.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 啟動判斷的結果，只由 `LaunchFacts` 決定，不讀寫任何檔案
enum LaunchDecision: Equatable, Sendable {

    /// 先做這一步，再重新判斷
    ///
    /// - Parameter step: 要做的步驟
    case perform(LaunchStep)

    /// 顯示主內容
    ///
    /// - Parameter primaryStore: 這次啟動以哪一個資料庫為主
    case enter(MigrationPrimaryStore)

    /// 顯示阻擋畫面
    ///
    /// - Parameter reason: 不能顯示主內容的原因
    case block(LaunchBlockReason)

    /// SwiftData 打不開，還不能切換，要先復原它的檔案
    case requireLegacyStoreRecovery

    // MARK: - Properties

    /// 落地開始過這麼多次仍沒有完成後，不再自動執行
    static let maximumLandingAttempts = 2
}

// MARK: - Internal Method

extension LaunchDecision {

    /// 由上往下，先成立的先處理
    ///
    /// - Parameter facts: 目前看到的狀況
    /// - Returns: 下一步；不會要求 `attemptedSteps` 裡做過的步驟
    static func next(for facts: LaunchFacts) -> Self {
        switch facts.stateAccess {
        case .newerSchema:
            .block(.newerState)

        case .unreadable:
            // 檔案裡可能記著共用資料庫是主要來源，不能推斷
            .block(.stateFileUnavailable)

        case .notEstablished:
            nextWithoutState(facts)

        case .established(let state) where state.primaryStore == .shared:
            nextForSharedPrimary(state, facts)

        case .established(let state):
            nextForLegacyPrimary(state, facts)
        }
    }
}

// MARK: - Private Method

private extension LaunchDecision {

    /// 沒有可用的狀態檔：先由共用資料庫的紀錄推斷並寫出來
    ///
    /// - Parameter facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextWithoutState(_ facts: LaunchFacts) -> Self {
        // 使用者重試時再開啟一次，否則中斷的次數不會歸零，重試永遠回到同一個畫面
        guard !facts.isLedgerSuspended || facts.isRetrying else {
            return .block(.stateFileUnavailable)
        }
        guard facts.ledgerAccess != .notOpened else {
            return .perform(.openLedger)
        }
        guard facts.attemptedSteps.contains(.establishState) else {
            return .perform(.establishState)
        }
        guard !facts.ledgerAccess.markers.indicatesSharedPrimary else {
            return .block(.stateFileUnavailable)
        }
        // 寫不出狀態檔時，確定是 SwiftData 為主才放行
        return enterSwiftData(facts, sharedBuild: .block(.stateFileUnavailable))
    }

    /// 以 SwiftData 進入主內容；以共用資料庫為主的版本沒有 SwiftData 的帳本可以顯示
    ///
    /// - Parameters:
    ///   - facts: 目前看到的狀況
    ///   - sharedBuild: 以共用資料庫為主的版本改做的事
    /// - Returns: 下一步
    static func enterSwiftData(_ facts: LaunchFacts, sharedBuild: Self) -> Self {
        switch facts.buildPrimaryStore {
        case .swiftData:
            .enter(.swiftData)

        case .shared:
            sharedBuild
        }
    }

    /// SwiftData 是主要來源：以 SwiftData 為主的版本在共用資料庫有問題時不擋主內容，只有它可能是唯一有訂單的
    /// 一份時才由使用者決定；以共用資料庫為主的版本接著切換，切換不了就阻擋
    ///
    /// - Parameters:
    ///   - state: 狀態檔的內容
    ///   - facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForLegacyPrimary(_ state: MigrationState, _ facts: LaunchFacts) -> Self {
        guard facts.isLegacyStoreAvailable else {
            // 以 SwiftData 為主的版本由 `MigrationOperations` 改為顯示 SwiftData 打不開的畫面
            return enterSwiftData(facts, sharedBuild: .requireLegacyStoreRecovery)
        }
        // 這次已經開啟成功時沒有要避開的
        if facts.isLedgerSuspended, facts.ledgerAccess == .notOpened,
           let decision = nextWhileSuspended(state, facts) {
            return decision
        }
        guard state.pendingMoveAsideDirectoryName == nil else {
            return facts.attemptedSteps.contains(.moveAside)
                ? enterSwiftData(facts, sharedBuild: .block(.switchAborted(.moveAsideUnfinished)))
                : .perform(.moveAside)
        }

        switch facts.ledgerAccess {
        case .notOpened:
            return .perform(.openLedger)

        case .missing:
            return nextForSwitch(state, facts)

        case .newerSchema, .unopenable, .unreadable:
            return nextForBrokenLedger(facts)

        case .readable(let status):
            let isRepairNeeded = state.landedAt != nil && state.landedAt != status.landedAt
            guard !isRepairNeeded || facts.attemptedSteps.contains(.repairLandingRecord) else {
                return .perform(.repairLandingRecord)
            }
            return nextForReadableLedger(status, state, facts)
        }
    }

    /// 開啟共用資料庫連續讓 App 終止：自動的啟動不再碰它；使用者重試時，SwiftData 有訂單就不開啟舊檔移開
    ///
    /// - Parameters:
    ///   - state: 狀態檔的內容
    ///   - facts: 目前看到的狀況
    /// - Returns: 下一步；要照一般流程開啟一次時為 `nil`
    static func nextWhileSuspended(_ state: MigrationState, _ facts: LaunchFacts) -> Self? {
        guard facts.buildPrimaryStore == .shared, facts.isRetrying else {
            return facts.attemptedSteps.contains(.protectLedger)
                ? enterSwiftData(facts, sharedBuild: .block(.switchAborted(.repeatedInterruptions)))
                : .perform(.protectLedger)
        }
        // 移開做到一半時不看筆數，以同一個名稱、不開啟舊檔接著做完
        if state.pendingMoveAsideDirectoryName == nil {
            switch facts.legacyOrders {
            case .notCounted where !facts.attemptedSteps.contains(.countLegacyOrders):
                return .perform(.countLegacyOrders)

            case .counted(let count) where count > 0:
                break

            case .notCounted, .unreadable, .counted:
                // 共用資料庫可能是唯一有訂單的一份，開啟一次才能讓使用者選擇
                return nil
            }
        }
        return facts.attemptedSteps.contains(.moveAsideWithoutOpening)
            ? .block(.switchAborted(.moveAsideUnfinished))
            : .perform(.moveAsideWithoutOpening)
    }

    /// 共用資料庫打不開、版本較新或讀不出來：還能移開就移開，之後重新匯入
    ///
    /// - Parameter facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForBrokenLedger(_ facts: LaunchFacts) -> Self {
        let isAttempted = facts.attemptedSteps.contains(.moveAside)
        // 使用者重試時多保留一份，放行一次
        let isAllowed = facts.canMoveAsideAutomatically
            || facts.isRetrying && facts.buildPrimaryStore == .shared
        guard !isAttempted, isAllowed else {
            return enterSwiftData(
                facts,
                sharedBuild: .block(
                    .switchAborted(
                        isAttempted ? .sharedDatabaseUnreadable : .tooManyMovedAsideCopies
                    )
                )
            )
        }
        return .perform(.moveAside)
    }

    /// SwiftData 是主要來源，共用資料庫也讀得出來：SwiftData 沒有訂單而共用資料庫有時不可以清空它
    ///
    /// - Parameters:
    ///   - status: 共用資料庫的遷移狀態
    ///   - state: 狀態檔的內容
    ///   - facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForReadableLedger(
        _ status: SharedLedgerStatus,
        _ state: MigrationState,
        _ facts: LaunchFacts
    ) -> Self {
        guard status.orderCount > 0 else {
            return nextForSwitch(state, facts)
        }

        switch facts.legacyOrders {
        case .notCounted where !facts.attemptedSteps.contains(.countLegacyOrders):
            return .perform(.countLegacyOrders)

        case .counted(0):
            // 沒有完成標記的內容不完整，不能拿來還原，但仍可能是唯一的一份
            return .block(.legacyStoreEmpty(canRestore: status.importCompletedAt != nil))

        case .notCounted, .unreadable, .counted:
            return nextForSwitch(state, facts)
        }
    }

    /// 沒有其他要處理的事：以共用資料庫為主的版本切換一次，連續失敗或中斷太多次之後只在使用者重試時執行
    ///
    /// - Parameters:
    ///   - state: 狀態檔的內容
    ///   - facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForSwitch(_ state: MigrationState, _ facts: LaunchFacts) -> Self {
        guard facts.buildPrimaryStore == .shared else {
            return .enter(.swiftData)
        }
        guard !facts.attemptedSteps.contains(.switchPrimary) else {
            guard case .aborted(let reason) = facts.switchOutcome else {
                return .block(.switchAborted(.switchAborted))
            }
            return .block(.switchAborted(reason))
        }
        let failureCount = facts.ledgerAccess.status?.consecutiveImportFailures ?? 0
        guard facts.isRetrying || failureCount < MigrationMode.maximumConsecutiveFailures else {
            return .block(.switchAborted(.repeatedFailures))
        }
        guard facts.isRetrying
                || state.unfinishedImportCount < MigrationMode.maximumUnfinishedImports else {
            return .block(.switchAborted(.repeatedInterruptions))
        }
        guard case .readable = facts.ledgerAccess else {
            return .perform(.switchPrimary)
        }

        // 切換之後才發現毀損就只能由使用者選擇，切換之前還可以移開再重新匯入
        guard let isLedgerIntact = facts.isLedgerIntact else {
            return .perform(.checkLedger)
        }
        guard isLedgerIntact else {
            return nextForDamagedLedger(facts)
        }
        return .perform(.switchPrimary)
    }

    /// 切換之前發現共用資料庫毀損：還能移開就移開，之後重新匯入
    ///
    /// - Parameter facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForDamagedLedger(_ facts: LaunchFacts) -> Self {
        // 讀不到 SwiftData 的筆數時，共用資料庫可能是唯一有訂單的一份
        guard facts.legacyOrders != .unreadable else {
            return .block(.switchAborted(.legacyStoreUnavailable))
        }
        guard !facts.attemptedSteps.contains(.moveAside) else {
            return .block(.switchAborted(.sharedDatabaseUnreadable))
        }
        return facts.canMoveAsideAutomatically || facts.isRetrying
            ? .perform(.moveAside)
            : .block(.switchAborted(.tooManyMovedAsideCopies))
    }

    /// 共用資料庫是主要來源：能用才繼續，否則由使用者決定
    ///
    /// - Parameters:
    ///   - state: 狀態檔的內容
    ///   - facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForSharedPrimary(_ state: MigrationState, _ facts: LaunchFacts) -> Self {
        // 使用者重試時再開啟一次
        guard !facts.isLedgerSuspended || facts.isRetrying else {
            return .block(.sharedUnavailable(.repeatedInterruptions))
        }

        switch facts.ledgerAccess {
        case .notOpened:
            return .perform(.openLedger)

        case .missing:
            return .block(.sharedUnavailable(.fileMissing))

        case .newerSchema:
            return .block(.sharedUnavailable(.newerSchema))

        case .unopenable, .unreadable:
            return .block(.sharedUnavailable(.unreadable))

        case .readable(let status):
            return nextForReadableSharedPrimary(status, state, facts)
        }
    }

    /// 共用資料庫是主要來源，也讀得出遷移狀態
    ///
    /// - Parameters:
    ///   - status: 共用資料庫的遷移狀態
    ///   - state: 狀態檔的內容
    ///   - facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForReadableSharedPrimary(
        _ status: SharedLedgerStatus,
        _ state: MigrationState,
        _ facts: LaunchFacts
    ) -> Self {
        guard !state.isPrimaryUnconfirmed else {
            // 從沒切換過的裝置也可能推斷成這樣，沒有重新推斷就落地會刪除 SwiftData 較新的訂單
            return facts.attemptedSteps.contains(.establishState)
                ? .block(.stateFileUnavailable)
                : .perform(.establishState)
        }
        guard let isLedgerIntact = facts.isLedgerIntact else {
            return .perform(.checkLedger)
        }
        guard isLedgerIntact else {
            return .block(.sharedUnavailable(.damaged))
        }
        guard status.importCompletedAt != nil else {
            return .block(.sharedUnavailable(.importNotCompleted))
        }
        // SwiftData 打不開時沒有可以比較的訂單，也不會改動它
        if status.orderCount == 0, facts.legacyOrders != .counted(0), facts.isLegacyStoreAvailable {
            // 讀不到 SwiftData 的筆數時當成有訂單，之後才不會清空它
            return facts.attemptedSteps.contains(.countLegacyOrders)
                ? .block(.sharedUnavailable(.ordersMissing))
                : .perform(.countLegacyOrders)
        }
        return switch facts.buildPrimaryStore {
        case .swiftData:
            nextForLanding(status, facts)

        case .shared:
            nextForSwitchedLedger(status, state, facts)
        }
    }

    /// 已經以共用資料庫為主：共用資料庫的紀錄不完整時先補寫，寫不進去也照常使用
    ///
    /// - Parameters:
    ///   - status: 共用資料庫的遷移狀態
    ///   - state: 狀態檔的內容
    ///   - facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForSwitchedLedger(
        _ status: SharedLedgerStatus,
        _ state: MigrationState,
        _ facts: LaunchFacts
    ) -> Self {
        let isSwitchTimeOutdated = state.switchedAt.map { switchedAt in
            status.switchedAt.map { $0 < switchedAt } ?? true
        } ?? false
        let isRepairNeeded = isSwitchTimeOutdated || status.landing.isUnfinished
        return isRepairNeeded && !facts.attemptedSteps.contains(.repairSwitchRecord)
            ? .perform(.repairSwitchRecord)
            : .enter(.shared)
    }

    /// 要以 SwiftData 為主的版本：把共用資料庫的資料寫回去，試過幾次仍沒有完成時由使用者決定
    ///
    /// - Parameters:
    ///   - status: 共用資料庫的遷移狀態
    ///   - facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForLanding(_ status: SharedLedgerStatus, _ facts: LaunchFacts) -> Self {
        let attemptCount = status.landing.attemptCount
        guard !facts.attemptedSteps.contains(.land) else {
            return .block(
                facts.landingBlockReason ?? .landingFailed(.failed, attemptCount: attemptCount)
            )
        }
        guard facts.isRetrying || attemptCount < maximumLandingAttempts else {
            return .block(
                .landingFailed(status.landing.failure ?? .interrupted, attemptCount: attemptCount)
            )
        }
        return .perform(.land)
    }
}
