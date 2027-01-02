//
//  LaunchDecider.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/31.
//

/// 依啟動的條件決定下一步，不讀寫任何檔案
struct LaunchDecider: Sendable {

    // MARK: - Properties

    /// 判斷下一步的條件
    let conditions: LaunchConditions
}

// MARK: - Internal Method

extension LaunchDecider {

    /// 由上往下，先成立的先處理
    ///
    /// - Returns: 下一步；不會要求 `attemptedSteps` 裡做過的步驟
    func decide() -> LaunchDecision {
        switch conditions.stateAccess {
        case .newerSchema:
            .block(.newerState)

        case .unreadable:
            nextWithUnreadableState()

        case .notEstablished:
            nextWithoutState()

        case .established(let state) where state.primaryStore == .shared:
            nextForSharedPrimary(state)

        case .established(let state):
            nextWithoutPrimaryLedger(state)
        }
    }
}

// MARK: - Private Method

private extension LaunchDecider {

    /// 狀態檔讀不到：檔案裡可能記著共用資料庫是主要來源，不能推斷，也不改動任何一邊
    ///
    /// - Returns: 下一步；先讀共用資料庫的紀錄，才能說明選了之後會用哪一份資料
    func nextWithUnreadableState() -> LaunchDecision {
        guard conditions.ledgerAccess != .notOpened || !conditions.canOpenLedger else {
            return .perform(.openLedger)
        }
        let canRebuildState = conditions.ledgerAccess.status?.canRebuildState ?? false
        return .block(.stateFileUnreadable(canRebuildFromLedger: canRebuildState))
    }

    /// 沒有可用的狀態檔：由共用資料庫的紀錄推斷並寫出來；之前開啟它一直終止時不開啟，先當成它是主要來源
    ///
    /// - Returns: 下一步
    func nextWithoutState() -> LaunchDecision {
        guard conditions.ledgerAccess != .notOpened || !conditions.canOpenLedger else {
            return .perform(.openLedger)
        }
        return conditions.attemptedSteps.contains(.establishState)
            ? .block(.stateFileUnwritable)
            : .perform(.establishState)
    }

    /// 共用資料庫不是主要來源：先做完上次的移開，再看是由使用者決定、全新開始，還是匯入 SwiftData
    ///
    /// - Parameter state: 狀態檔的內容
    /// - Returns: 下一步
    func nextWithoutPrimaryLedger(_ state: MigrationState) -> LaunchDecision {
        guard state.pendingMoveAsideDirectoryName == nil else {
            return nextForPendingMove()
        }
        guard !state.isLegacyStoreRetired else {
            return nextForRetiredStore()
        }

        switch conditions.legacyStore {
        case .missing:
            return nextForNewInstallation()

        case .notOpened:
            return .perform(.openLegacyStore)

        case .unopenable:
            return .requireLegacyStoreRecovery

        case .opened:
            return nextForPendingImport(state)
        }
    }

    /// 上次移開到一半：以同一個名稱接著做完；之前開啟它一直終止時，不開啟就移開
    ///
    /// - Returns: 下一步
    func nextForPendingMove() -> LaunchDecision {
        let step: LaunchStep = conditions.isLedgerAvoided ? .moveAsideWithoutOpening : .moveAside
        guard conditions.canOpenLedger, !conditions.attemptedSteps.contains(step) else {
            return .block(.moveAsideUnfinished)
        }
        return .perform(step)
    }

    /// SwiftData 已經退役：它的資料比移開的共用資料庫舊，不自動匯入，也不自動清空
    ///
    /// - Returns: 下一步；先開啟共用資料庫，畫面才能說明它有幾筆訂單
    func nextForRetiredStore() -> LaunchDecision {
        conditions.ledgerAccess == .notOpened && conditions.canOpenLedger
            ? .perform(.openLedger)
            : .block(.legacyStoreRetired)
    }

    /// 裝置上沒有 SwiftData：建立空的共用資料庫並直接以它為主；已經有內容時由使用者決定
    ///
    /// - Returns: 下一步
    func nextForNewInstallation() -> LaunchDecision {
        switch conditions.ledgerAccess {
        case .notOpened:
            return conditions.canOpenLedger
                ? .perform(.openLedger)
                : .block(.sharedUnavailable(.repeatedInterruptions))

        case .missing:
            return conditions.attemptedSteps.contains(.createLedger)
                ? .block(.sharedUnavailable(.notCreated))
                : .perform(.createLedger)

        case .newerSchema:
            return .block(.sharedUnavailable(.newerSchema))

        case .unopenable, .unreadable:
            return .block(.sharedUnavailable(.unreadable))

        case .readable(let status):
            guard conditions.ledgerIntegrity != .unchecked else {
                return .perform(.checkLedger)
            }
            guard conditions.ledgerIntegrity == .intact else {
                return blockForUnusableLedger()
            }
            guard status.orderCount == 0 else {
                return .block(.legacyStoreEmpty(canRestore: status.isFilled))
            }
            return conditions.attemptedSteps.contains(.recordNewInstallation)
                ? .block(.stateFileUnwritable)
                : .perform(.recordNewInstallation)
        }
    }

    /// SwiftData 等著匯入：接著匯入並切換，切換不了就阻擋；共用資料庫可能是唯一有訂單的一份時由使用者決定
    ///
    /// - Parameter state: 狀態檔的內容
    /// - Returns: 下一步
    func nextForPendingImport(_ state: MigrationState) -> LaunchDecision {
        // 這次已經開啟成功時沒有要避開的
        if conditions.isLedgerAvoided, let decision = nextWhileAvoidingLedger() {
            return decision
        }

        switch conditions.ledgerAccess {
        case .notOpened:
            return .perform(.openLedger)

        case .missing:
            return nextForSwitch(state)

        case .newerSchema, .unopenable, .unreadable:
            return nextForUnusableLedger()

        case .readable(let status):
            let isRepairNeeded = state.landedAt != nil && state.landedAt != status.landedAt
            guard !isRepairNeeded || conditions.attemptedSteps.contains(.repairLandingRecord) else {
                return .perform(.repairLandingRecord)
            }
            return nextForReadableLedger(status, state)
        }
    }

    /// 開啟共用資料庫連續讓 App 終止：自動的啟動不再碰它；使用者重試時，SwiftData 有訂單就不開啟舊檔移開
    ///
    /// - Returns: 下一步；要照一般流程開啟一次時為 `nil`
    func nextWhileAvoidingLedger() -> LaunchDecision? {
        guard conditions.attemptedSteps.contains(.countLegacyOrders) else {
            return .perform(.countLegacyOrders)
        }
        let canImportOrders = conditions.legacyOrders.count.map { $0 > 0 } ?? false
        guard conditions.canOpenLedger else {
            // 共用資料庫可能是唯一有訂單的一份時，重試只會再開啟它，要另外提供移開保留
            return conditions.attemptedSteps.contains(.protectLedger)
                ? .block(.openingInterrupted(canMoveAside: !canImportOrders))
                : .perform(.protectLedger)
        }
        guard canImportOrders else {
            // 開啟一次才能讓使用者選擇用哪一份
            return nil
        }
        return conditions.attemptedSteps.contains(.moveAsideWithoutOpening)
            ? .block(.moveAsideUnfinished)
            : .perform(.moveAsideWithoutOpening)
    }

    /// 共用資料庫打不開、版本較新或讀不出來：算不出它有沒有訂單，SwiftData 有訂單才自動移開
    ///
    /// - Returns: 下一步；共用資料庫可能是唯一有訂單的一份時，由使用者確認移開
    func nextForUnusableLedger() -> LaunchDecision {
        guard !conditions.attemptedSteps.contains(.moveAside) else {
            return nextForBrokenLedger()
        }

        switch conditions.legacyOrders {
        case .notCounted where !conditions.attemptedSteps.contains(.countLegacyOrders):
            return .perform(.countLegacyOrders)

        case .notCounted, .unreadable:
            return .block(.switchNotCompleted(.legacyStoreUnavailable))

        case .counted(0):
            return .block(.switchNotCompleted(.sharedLedgerUnreadable))

        case .counted:
            return nextForBrokenLedger()
        }
    }

    /// 共用資料庫不能用，而且不是唯一有訂單的一份：還能移開就移開，之後重新匯入
    ///
    /// - Returns: 下一步
    func nextForBrokenLedger() -> LaunchDecision {
        guard !conditions.attemptedSteps.contains(.moveAside) else {
            return .block(.switchNotCompleted(.sharedLedgerUnreadable))
        }
        return conditions.canMoveAside
            ? .perform(.moveAside)
            : .block(.switchNotCompleted(.tooManyMovedAsideCopies))
    }

    /// SwiftData 等著匯入，共用資料庫也讀得出來：SwiftData 沒有訂單而共用資料庫有時不可以清空它，沒有毀損才能拿來還原
    ///
    /// - Parameters:
    ///   - status: 共用資料庫的遷移狀態
    ///   - state: 狀態檔的內容
    /// - Returns: 下一步
    func nextForReadableLedger(
        _ status: SharedLedgerStatus,
        _ state: MigrationState
    ) -> LaunchDecision {
        guard status.orderCount > 0 else {
            return nextForSwitch(state)
        }

        switch conditions.legacyOrders {
        case .notCounted where !conditions.attemptedSteps.contains(.countLegacyOrders):
            return .perform(.countLegacyOrders)

        case .counted(0):
            guard conditions.ledgerIntegrity != .unchecked else {
                return .perform(.checkLedger)
            }
            guard conditions.ledgerIntegrity == .intact else {
                // 它是唯一有訂單的一份，不自動移開；還原之後會直接以它為主，毀損或沒有檢查完時都不提供還原
                return .block(.switchNotCompleted(.sharedLedgerUnreadable))
            }
            // 沒有完成標記的內容不完整，不能拿來還原，但仍可能是唯一的一份
            return .block(.legacyStoreEmpty(canRestore: status.isFilled))

        case .notCounted, .unreadable, .counted:
            return nextForSwitch(state)
        }
    }

    /// 沒有其他要處理的事：切換一次，連續失敗或中斷太多次之後只在使用者重試時執行
    ///
    /// - Parameter state: 狀態檔的內容
    /// - Returns: 下一步
    func nextForSwitch(_ state: MigrationState) -> LaunchDecision {
        guard !conditions.attemptedSteps.contains(.switchPrimary) else {
            guard case .aborted(let reason) = conditions.switchOutcome else {
                return .block(.switchNotCompleted(.switchAborted))
            }
            return .block(.switchNotCompleted(reason))
        }
        let canPassLimit = conditions.allowances.canImportPastLimit
        let status = conditions.ledgerAccess.status
        let hasReachedFailureLimit = status?.hasReachedImportFailureLimit ?? false
        guard canPassLimit || !hasReachedFailureLimit else {
            return .block(.switchNotCompleted(.repeatedFailures))
        }
        // 使用者自己關閉 App 也會算一次沒有結束的匯入，因此上限比連續失敗寬鬆
        let maximumUnfinishedImports = 5
        guard canPassLimit || state.unfinishedImportCount < maximumUnfinishedImports else {
            return .block(.switchNotCompleted(.repeatedInterruptions))
        }
        guard case .readable = conditions.ledgerAccess else {
            return .perform(.switchPrimary)
        }

        // 切換之後才發現毀損就只能由使用者選擇，切換之前還可以移開再重新匯入
        switch conditions.ledgerIntegrity {
        case .unchecked:
            return .perform(.checkLedger)

        case .notCompleted:
            // 不知道有沒有毀損，不自動移開也不切換；讀不到 SwiftData 的筆數時，它可能是唯一有訂單的一份，不提供移開
            return .block(
                .switchNotCompleted(
                    conditions.legacyOrders == .unreadable
                        ? .legacyStoreUnavailable
                        : .sharedLedgerUnreadable
                )
            )

        case .damaged:
            return nextForDamagedLedger()

        case .intact:
            return .perform(.switchPrimary)
        }
    }

    /// 要直接使用的共用資料庫沒有通過檢查：分開說明內容有問題與這次沒有檢查完
    ///
    /// - Returns: 對應原因的阻擋畫面
    func blockForUnusableLedger() -> LaunchDecision {
        switch conditions.ledgerIntegrity {
        case .damaged:
            .block(.sharedUnavailable(.damaged))

        case .notCompleted, .unchecked, .intact:
            .block(.sharedUnavailable(.unreadable))
        }
    }

    /// 切換之前發現共用資料庫毀損：還能移開就移開，之後重新匯入
    ///
    /// - Returns: 下一步
    func nextForDamagedLedger() -> LaunchDecision {
        // 讀不到 SwiftData 的筆數時，共用資料庫可能是唯一有訂單的一份
        guard conditions.legacyOrders != .unreadable else {
            return .block(.switchNotCompleted(.legacyStoreUnavailable))
        }
        return nextForBrokenLedger()
    }

    /// 共用資料庫是主要來源：能用才繼續，否則由使用者決定；不會因此開啟或匯入 SwiftData
    ///
    /// - Parameter state: 狀態檔的內容
    /// - Returns: 下一步
    func nextForSharedPrimary(_ state: MigrationState) -> LaunchDecision {
        switch conditions.ledgerAccess {
        case .notOpened:
            return conditions.canOpenLedger
                ? .perform(.openLedger)
                : .block(.sharedUnavailable(.repeatedInterruptions))

        case .missing:
            return .block(.sharedUnavailable(.fileMissing))

        case .newerSchema:
            return .block(.sharedUnavailable(.newerSchema))

        case .unopenable, .unreadable:
            return .block(.sharedUnavailable(.unreadable))

        case .readable(let status):
            return nextForReadableSharedPrimary(status, state)
        }
    }

    /// 共用資料庫是主要來源，也讀得出遷移狀態
    ///
    /// - Parameters:
    ///   - status: 共用資料庫的遷移狀態
    ///   - state: 狀態檔的內容
    /// - Returns: 下一步
    func nextForReadableSharedPrimary(
        _ status: SharedLedgerStatus,
        _ state: MigrationState
    ) -> LaunchDecision {
        guard !state.isPrimaryUnconfirmed else {
            // 從沒切換過的裝置也可能推斷成這樣，沒有重新推斷就使用會看不到 SwiftData 較新的訂單
            return conditions.attemptedSteps.contains(.establishState)
                ? .block(.stateFileUnwritable)
                : .perform(.establishState)
        }
        guard conditions.ledgerIntegrity != .unchecked else {
            return .perform(.checkLedger)
        }
        guard conditions.ledgerIntegrity == .intact else {
            return blockForUnusableLedger()
        }
        guard status.isFilled else {
            return .block(.sharedUnavailable(.importNotCompleted))
        }
        return nextForSwitchedLedger(status, state)
    }

    /// 已經以共用資料庫為主：裝置上還有 SwiftData 時先在狀態檔記下它退役，寫不進去就不能繼續；共用資料庫的紀錄不完整時
    /// 接著補寫，寫不進去也照常使用，下次啟動再補
    ///
    /// - Parameters:
    ///   - status: 共用資料庫的遷移狀態
    ///   - state: 狀態檔的內容
    /// - Returns: 下一步
    func nextForSwitchedLedger(
        _ status: SharedLedgerStatus,
        _ state: MigrationState
    ) -> LaunchDecision {
        // 帳本從空白開始之後兩邊沒有相同過，退役的時間在選擇當時就決定了
        let hasLegacyData = conditions.legacyStore != .missing && status.lastMatchedAt != nil
        guard !hasLegacyData
                || !state.isRetirementNeeded(lastMatchedAt: status.lastMatchedAt) else {
            // 沒有退役的紀錄就使用時，之後共用資料庫被移開會自動匯入已經過期的 SwiftData
            return conditions.attemptedSteps.contains(.retireLegacyStore)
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
            || (conditions.hasWriteBackRecord && state.retirement != nil)
        return isRepairNeeded && !conditions.attemptedSteps.contains(.repairSwitchRecord)
            ? .perform(.repairSwitchRecord)
            : .enter
    }
}
