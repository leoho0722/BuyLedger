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

    /// 以共用資料庫顯示主內容
    case enter

    /// 顯示阻擋畫面
    ///
    /// - Parameter reason: 不能顯示主內容的原因
    case block(LaunchBlockReason)

    /// SwiftData 打不開，還不能切換，要先復原它的檔案
    case requireLegacyStoreRecovery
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
            nextWithUnreadableState(facts)

        case .notEstablished:
            nextWithoutState(facts)

        case .established(let state) where state.primaryStore == .shared:
            nextForSharedPrimary(state, facts)

        case .established(let state):
            nextWithoutPrimaryLedger(state, facts)
        }
    }
}

// MARK: - Private Method

private extension LaunchDecision {

    /// 狀態檔讀不到：檔案裡可能記著共用資料庫是主要來源，不能推斷，也不改動任何一邊
    ///
    /// - Parameter facts: 目前看到的狀況
    /// - Returns: 下一步；先讀共用資料庫的紀錄，才能說明選了之後會用哪一份資料
    static func nextWithUnreadableState(_ facts: LaunchFacts) -> Self {
        guard facts.ledgerAccess != .notOpened || !facts.canOpenLedger else {
            return .perform(.openLedger)
        }
        let canRebuildState = facts.ledgerAccess.status?.canRebuildState ?? false
        return .block(.stateFileUnreadable(canRebuildFromLedger: canRebuildState))
    }

    /// 沒有可用的狀態檔：由共用資料庫的紀錄推斷並寫出來；之前開啟它一直終止時不開啟，先當成它是主要來源
    ///
    /// - Parameter facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextWithoutState(_ facts: LaunchFacts) -> Self {
        guard facts.ledgerAccess != .notOpened || !facts.canOpenLedger else {
            return .perform(.openLedger)
        }
        return facts.attemptedSteps.contains(.establishState)
            ? .block(.stateFileUnwritable)
            : .perform(.establishState)
    }

    /// 共用資料庫不是主要來源：先做完上次的移開，再看是由使用者決定、全新開始，還是匯入 SwiftData
    ///
    /// - Parameters:
    ///   - state: 狀態檔的內容
    ///   - facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextWithoutPrimaryLedger(_ state: MigrationState, _ facts: LaunchFacts) -> Self {
        guard state.pendingMoveAsideDirectoryName == nil else {
            return nextForPendingMove(facts)
        }
        guard !state.isLegacyStoreRetired else {
            return nextForRetiredStore(facts)
        }

        switch facts.legacyStore {
        case .missing:
            return nextForNewInstallation(facts)

        case .notOpened:
            return .perform(.openLegacyStore)

        case .unopenable:
            return .requireLegacyStoreRecovery

        case .opened:
            return nextForPendingImport(state, facts)
        }
    }

    /// 上次移開到一半：以同一個名稱接著做完；之前開啟它一直終止時，不開啟就移開
    ///
    /// - Parameter facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForPendingMove(_ facts: LaunchFacts) -> Self {
        let step: LaunchStep = facts.isLedgerAvoided ? .moveAsideWithoutOpening : .moveAside
        guard facts.canOpenLedger, !facts.attemptedSteps.contains(step) else {
            return .block(.moveAsideUnfinished)
        }
        return .perform(step)
    }

    /// SwiftData 已經退役：它的資料比移開的共用資料庫舊，不自動匯入，也不自動清空
    ///
    /// - Parameter facts: 目前看到的狀況
    /// - Returns: 下一步；先開啟共用資料庫，畫面才能說明它有幾筆訂單
    static func nextForRetiredStore(_ facts: LaunchFacts) -> Self {
        facts.ledgerAccess == .notOpened && facts.canOpenLedger
            ? .perform(.openLedger)
            : .block(.legacyStoreRetired)
    }

    /// 裝置上沒有 SwiftData：建立空的共用資料庫並直接以它為主；已經有內容時由使用者決定
    ///
    /// - Parameter facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForNewInstallation(_ facts: LaunchFacts) -> Self {
        switch facts.ledgerAccess {
        case .notOpened:
            return facts.canOpenLedger
                ? .perform(.openLedger)
                : .block(.sharedUnavailable(.repeatedInterruptions))

        case .missing:
            return facts.attemptedSteps.contains(.createLedger)
                ? .block(.sharedUnavailable(.notCreated))
                : .perform(.createLedger)

        case .newerSchema:
            return .block(.sharedUnavailable(.newerSchema))

        case .unopenable, .unreadable:
            return .block(.sharedUnavailable(.unreadable))

        case .readable(let status):
            guard facts.ledgerIntegrity != .unchecked else {
                return .perform(.checkLedger)
            }
            guard facts.ledgerIntegrity == .intact else {
                return .block(.sharedUnavailable(.damaged))
            }
            guard status.orderCount == 0 else {
                return .block(.legacyStoreEmpty(canRestore: status.isFilled))
            }
            return facts.attemptedSteps.contains(.recordNewInstallation)
                ? .block(.stateFileUnwritable)
                : .perform(.recordNewInstallation)
        }
    }

    /// SwiftData 等著匯入：接著匯入並切換，切換不了就阻擋；共用資料庫可能是唯一有訂單的一份時由使用者決定
    ///
    /// - Parameters:
    ///   - state: 狀態檔的內容
    ///   - facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForPendingImport(_ state: MigrationState, _ facts: LaunchFacts) -> Self {
        // 這次已經開啟成功時沒有要避開的
        if facts.isLedgerAvoided, let decision = nextWhileAvoidingLedger(facts) {
            return decision
        }

        switch facts.ledgerAccess {
        case .notOpened:
            return .perform(.openLedger)

        case .missing:
            return nextForSwitch(state, facts)

        case .newerSchema, .unopenable, .unreadable:
            return nextForUnusableLedger(facts)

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
    /// - Parameter facts: 目前看到的狀況
    /// - Returns: 下一步；要照一般流程開啟一次時為 `nil`
    static func nextWhileAvoidingLedger(_ facts: LaunchFacts) -> Self? {
        guard facts.attemptedSteps.contains(.countLegacyOrders) else {
            return .perform(.countLegacyOrders)
        }
        let canImportOrders = facts.legacyOrders.count.map { $0 > 0 } ?? false
        guard facts.canOpenLedger else {
            // 共用資料庫可能是唯一有訂單的一份時，重試只會再開啟它，要另外提供移開保留
            return facts.attemptedSteps.contains(.protectLedger)
                ? .block(.openingInterrupted(canMoveAside: !canImportOrders))
                : .perform(.protectLedger)
        }
        guard canImportOrders else {
            // 開啟一次才能讓使用者選擇用哪一份
            return nil
        }
        return facts.attemptedSteps.contains(.moveAsideWithoutOpening)
            ? .block(.moveAsideUnfinished)
            : .perform(.moveAsideWithoutOpening)
    }

    /// 共用資料庫打不開、版本較新或讀不出來：算不出它有沒有訂單，SwiftData 有訂單才自動移開
    ///
    /// - Parameter facts: 目前看到的狀況
    /// - Returns: 下一步；共用資料庫可能是唯一有訂單的一份時，由使用者確認移開
    static func nextForUnusableLedger(_ facts: LaunchFacts) -> Self {
        guard !facts.attemptedSteps.contains(.moveAside) else {
            return nextForBrokenLedger(facts)
        }

        switch facts.legacyOrders {
        case .notCounted where !facts.attemptedSteps.contains(.countLegacyOrders):
            return .perform(.countLegacyOrders)

        case .notCounted, .unreadable:
            return .block(.switchNotCompleted(.legacyStoreUnavailable))

        case .counted(0):
            return .block(.switchNotCompleted(.sharedLedgerUnreadable))

        case .counted:
            return nextForBrokenLedger(facts)
        }
    }

    /// 共用資料庫不能用，而且不是唯一有訂單的一份：還能移開就移開，之後重新匯入
    ///
    /// - Parameter facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForBrokenLedger(_ facts: LaunchFacts) -> Self {
        guard !facts.attemptedSteps.contains(.moveAside) else {
            return .block(.switchNotCompleted(.sharedLedgerUnreadable))
        }
        return facts.canMoveAside
            ? .perform(.moveAside)
            : .block(.switchNotCompleted(.tooManyMovedAsideCopies))
    }

    /// SwiftData 等著匯入，共用資料庫也讀得出來：SwiftData 沒有訂單而共用資料庫有時不可以清空它，沒有毀損才能拿來還原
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
            guard facts.ledgerIntegrity != .unchecked else {
                return .perform(.checkLedger)
            }
            guard facts.ledgerIntegrity == .intact else {
                // 它是唯一有訂單的一份，不自動移開；還原之後會直接以毀損的資料庫為主，所以也不提供還原
                return .block(.switchNotCompleted(.sharedLedgerUnreadable))
            }
            // 沒有完成標記的內容不完整，不能拿來還原，但仍可能是唯一的一份
            return .block(.legacyStoreEmpty(canRestore: status.isFilled))

        case .notCounted, .unreadable, .counted:
            return nextForSwitch(state, facts)
        }
    }

    /// 沒有其他要處理的事：切換一次，連續失敗或中斷太多次之後只在使用者重試時執行
    ///
    /// - Parameters:
    ///   - state: 狀態檔的內容
    ///   - facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForSwitch(_ state: MigrationState, _ facts: LaunchFacts) -> Self {
        guard !facts.attemptedSteps.contains(.switchPrimary) else {
            guard case .aborted(let reason) = facts.switchOutcome else {
                return .block(.switchNotCompleted(.switchAborted))
            }
            return .block(.switchNotCompleted(reason))
        }
        let canPassLimit = facts.allowances.canImportPastLimit
        let status = facts.ledgerAccess.status
        let hasReachedFailureLimit = status?.hasReachedImportFailureLimit ?? false
        guard canPassLimit || !hasReachedFailureLimit else {
            return .block(.switchNotCompleted(.repeatedFailures))
        }
        // 使用者自己關閉 App 也會算一次沒有結束的匯入，因此上限比連續失敗寬鬆
        let maximumUnfinishedImports = 5
        guard canPassLimit || state.unfinishedImportCount < maximumUnfinishedImports else {
            return .block(.switchNotCompleted(.repeatedInterruptions))
        }
        guard case .readable = facts.ledgerAccess else {
            return .perform(.switchPrimary)
        }

        // 切換之後才發現毀損就只能由使用者選擇，切換之前還可以移開再重新匯入
        guard facts.ledgerIntegrity != .unchecked else {
            return .perform(.checkLedger)
        }
        guard facts.ledgerIntegrity == .intact else {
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
            return .block(.switchNotCompleted(.legacyStoreUnavailable))
        }
        return nextForBrokenLedger(facts)
    }

    /// 共用資料庫是主要來源：能用才繼續，否則由使用者決定；不會因此開啟或匯入 SwiftData
    ///
    /// - Parameters:
    ///   - state: 狀態檔的內容
    ///   - facts: 目前看到的狀況
    /// - Returns: 下一步
    static func nextForSharedPrimary(_ state: MigrationState, _ facts: LaunchFacts) -> Self {
        switch facts.ledgerAccess {
        case .notOpened:
            return facts.canOpenLedger
                ? .perform(.openLedger)
                : .block(.sharedUnavailable(.repeatedInterruptions))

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
            // 從沒切換過的裝置也可能推斷成這樣，沒有重新推斷就使用會看不到 SwiftData 較新的訂單
            return facts.attemptedSteps.contains(.establishState)
                ? .block(.stateFileUnwritable)
                : .perform(.establishState)
        }
        guard facts.ledgerIntegrity != .unchecked else {
            return .perform(.checkLedger)
        }
        guard facts.ledgerIntegrity == .intact else {
            return .block(.sharedUnavailable(.damaged))
        }
        guard status.isFilled else {
            return .block(.sharedUnavailable(.importNotCompleted))
        }
        return nextForSwitchedLedger(status, state, facts)
    }

    /// 已經以共用資料庫為主：裝置上還有 SwiftData 時先在狀態檔記下它退役，寫不進去就不能繼續；共用資料庫的紀錄不完整時
    /// 接著補寫，寫不進去也照常使用，下次啟動再補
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
        // 帳本從空白開始之後兩邊沒有相同過，退役的時間在選擇當時就決定了
        let hasLegacyData = facts.legacyStore != .missing && status.lastMatchedAt != nil
        guard !hasLegacyData
                || !state.isRetirementNeeded(lastMatchedAt: status.lastMatchedAt) else {
            // 沒有退役的紀錄就使用時，之後共用資料庫被移開會自動匯入已經過期的 SwiftData
            return facts.attemptedSteps.contains(.retireLegacyStore)
                ? .block(.retirementNotRecorded)
                : .perform(.retireLegacyStore)
        }
        let isSwitchTimeOutdated = state.switchedAt.map { switchedAt in
            status.switchedAt.map { $0 < switchedAt } ?? true
        } ?? false
        let isRepairNeeded = isSwitchTimeOutdated
            || status.retirement != state.retirement
            || status.unfinishedLanding != nil
            // 沒有退役時不會刪除序號，補寫也不會改變它
            || (facts.hasWriteBackRecord && state.retirement != nil)
        return isRepairNeeded && !facts.attemptedSteps.contains(.repairSwitchRecord)
            ? .perform(.repairSwitchRecord)
            : .enter
    }
}
