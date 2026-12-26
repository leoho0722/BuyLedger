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
        guard !facts.isLedgerSuspended else {
            return .block(.stateFileUnavailable)
        }
        guard facts.ledgerAccess != .notOpened else {
            return .perform(.openLedger)
        }
        guard facts.attemptedSteps.contains(.establishState) else {
            return .perform(.establishState)
        }
        // 寫不出狀態檔時，確定是 SwiftData 為主才放行
        return facts.ledgerAccess.markers.indicatesSharedPrimary
            ? .block(.stateFileUnavailable)
            : .enter(.swiftData)
    }

    /// SwiftData 是主要來源：共用資料庫有問題也不擋主內容，只有它可能是唯一有訂單的一份時才由使用者決定；
    /// 都沒有問題時，要以共用資料庫為主的版本接著切換
    ///
    /// - Parameters:
    ///   - state: 狀態檔的內容
    ///   - facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForLegacyPrimary(_ state: MigrationState, _ facts: LaunchFacts) -> Self {
        guard facts.isLegacyStoreAvailable else {
            // 由 `MigrationOperations` 改為顯示 SwiftData 打不開的畫面
            return .enter(.swiftData)
        }
        guard !facts.isLedgerSuspended else {
            return facts.attemptedSteps.contains(.protectLedger)
                ? .enter(.swiftData)
                : .perform(.protectLedger)
        }
        let canMoveAside = !facts.attemptedSteps.contains(.moveAside)
        guard state.pendingMoveAsideDirectoryName == nil else {
            return canMoveAside ? .perform(.moveAside) : .enter(.swiftData)
        }

        switch facts.ledgerAccess {
        case .notOpened:
            return .perform(.openLedger)

        case .missing:
            return nextForSwitch(state, facts)

        case .newerSchema, .unopenable, .unreadable:
            return canMoveAside && facts.canMoveAsideAutomatically
                ? .perform(.moveAside)
                : .enter(.swiftData)

        case .readable(let status):
            let isRepairNeeded = state.landedAt != nil && state.landedAt != status.landedAt
            guard !isRepairNeeded || facts.attemptedSteps.contains(.repairLandingRecord) else {
                return .perform(.repairLandingRecord)
            }
            return nextForReadableLedger(status, state, facts)
        }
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

    /// 沒有其他要處理的事：要以共用資料庫為主的版本切換一次，連續失敗或中斷太多次之後不再自動執行
    ///
    /// - Parameters:
    ///   - state: 狀態檔的內容
    ///   - facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForSwitch(_ state: MigrationState, _ facts: LaunchFacts) -> Self {
        let failureCount = facts.ledgerAccess.status?.consecutiveImportFailures ?? 0
        guard facts.buildPrimaryStore == .shared,
              !facts.attemptedSteps.contains(.switchPrimary),
              failureCount < MigrationMode.maximumConsecutiveFailures,
              state.unfinishedImportCount < MigrationMode.maximumUnfinishedImports
        else {
            return .enter(.swiftData)
        }
        guard case .readable = facts.ledgerAccess else {
            return .perform(.switchPrimary)
        }

        // 切換之後才發現毀損就只能由使用者選擇，切換之前還可以移開再重新匯入
        guard let isLedgerIntact = facts.isLedgerIntact else {
            return .perform(.checkLedger)
        }
        guard isLedgerIntact else {
            // 讀不到 SwiftData 的筆數時，共用資料庫可能是唯一有訂單的一份
            return facts.canMoveAsideAutomatically
                && !facts.attemptedSteps.contains(.moveAside)
                && facts.legacyOrders != .unreadable
                ? .perform(.moveAside)
                : .enter(.swiftData)
        }
        return .perform(.switchPrimary)
    }

    /// 共用資料庫是主要來源：能用才繼續，否則由使用者決定
    ///
    /// - Parameters:
    ///   - state: 狀態檔的內容
    ///   - facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForSharedPrimary(_ state: MigrationState, _ facts: LaunchFacts) -> Self {
        guard !facts.isLedgerSuspended else {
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
