//
//  LaunchPreparation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import OSLog

/// 主內容出現之前的準備：重複「看狀況、決定下一步、執行」，直到可以顯示主內容或必須由使用者決定
struct LaunchPreparation: Sendable {

    // MARK: - Properties

    /// 遷移狀態檔
    let stateStore: MigrationStateStore

    /// 開啟與移開共用資料庫的方式
    let preparer: LedgerPreparer

    /// 共用資料庫
    let ledger: SharedLedger

    /// 計算 SwiftData 的訂單
    let legacyReader: LegacyLedgerReader

    /// 把共用資料庫的資料寫回 SwiftData 的方式
    let landing: LandingProcedure

    /// 以 SwiftData 現有的資料繼續的方式
    let continuation: LegacyStoreContinuation
}

// MARK: - Nested Types

extension LaunchPreparation {

    /// 準備的結果
    enum Outcome: Equatable, Sendable {

        /// 可以顯示主內容，以 SwiftData 為主
        ///
        /// - Parameter access: 共用資料庫的開啟與讀取結果
        case entered(SharedLedgerAccess)

        /// 不能顯示主內容
        ///
        /// - Parameter block: 阻擋畫面的內容
        case blocked(LaunchBlock)
    }
}

// MARK: - Computed Properties

extension LaunchPreparation {

    /// 第一個畫面使用的關卡；狀態檔由較新版本寫入時直接阻擋，不必等準備開始
    var initialGate: MigrationStatus.LaunchGate {
        guard case .newerSchema = stateStore.access else {
            return .checking
        }
        return .blocked(LaunchBlock(reason: .newerState))
    }
}

// MARK: - Internal Method

extension LaunchPreparation {

    /// 準備一次；每一個步驟最多執行一次，做不成時仍會有結果
    ///
    /// - Parameters:
    ///   - isRetrying: 是否由使用者要求重試，這時不看落地已經試過幾次
    ///   - onLanding: 開始把資料寫回 SwiftData 時呼叫，之後要顯示準備中的畫面
    /// - Returns: 準備的結果
    func run(isRetrying: Bool = false, onLanding: () -> Void) async -> Outcome {
        if isRetrying {
            preparer.clearUnfinishedLaunches()
        }
        preparer.reloadStateIfUnreadable()
        var facts = LaunchFacts(
            stateAccess: stateStore.access,
            isLedgerSuspended: preparer.isSuspended,
            canMoveAsideAutomatically: preparer.canMoveAsideAutomatically,
            isRetrying: isRetrying
        )
        // 到得出結果為止只計一次，途中的任何一步終止都算沒有做完
        var isCounted = false
        while true {
            switch LaunchDecision.next(for: facts) {
            case .perform(let step):
                if step == .land {
                    // 落地自己計次
                    preparer.clearUnfinishedLaunches()
                    onLanding()
                } else if !isCounted, !facts.isLedgerSuspended, preparer.hasLedgerDirectory() {
                    preparer.recordUnfinishedLaunch()
                    isCounted = true
                }
                await perform(step, updating: &facts)

            case .enter:
                finishCounting(isCounted)
                recordLaunch()
                return .entered(facts.ledgerAccess)

            case .block(let reason):
                finishCounting(isCounted)
                return .blocked(await makeBlock(reason))
            }
        }
    }

    /// 移開共用資料庫，以 SwiftData 現有的資料繼續
    ///
    /// - Parameter reason: 使用者做選擇時看到的原因
    /// - Returns: 準備的結果；沒有做成時維持同一個原因
    func continueWithLegacyStore(from reason: LaunchBlockReason) async -> Outcome {
        switch continuation.record(status: await ledger.status()) {
        case .recorded:
            break

        case .insufficientSpace(let requiredByteCount):
            return await makeInsufficientSpaceOutcome(requiredByteCount: requiredByteCount)

        case .failed:
            return .blocked(await makeFailedBlock(reason))
        }

        guard !preparer.isSuspended else {
            // 之前一直在開啟時終止，這次不再碰它，由下次啟動移開
            preparer.clearUnfinishedLaunches()
            recordLaunch()
            return .entered(.notOpened)
        }
        return await run { }
    }

    /// 把共用資料庫記為主要來源再寫回 SwiftData；寫到一半中斷時，下次啟動會接著寫
    ///
    /// - Parameter reason: 使用者做選擇時看到的原因
    /// - Returns: 準備的結果；狀態檔寫不進去時沒有開始，維持同一個原因
    func restoreFromSharedStore(from reason: LaunchBlockReason) async -> Outcome {
        do throws(MigrationStateError) {
            try await landing.makeSharedStorePrimary()
        } catch {
            AppLogger.persistence.error("沒有開始還原：\(String(describing: error))")
            return .blocked(await makeFailedBlock(reason))
        }
        return await run(isRetrying: true) { }
    }

    /// 使用者選的動作做完之後再判斷一次
    ///
    /// - Parameter reason: 使用者做選擇時看到的原因
    /// - Returns: 準備的結果；同一個原因還在時，畫面說明沒有做成
    func checkAgain(after reason: LaunchBlockReason) async -> Outcome {
        let outcome = await run(isRetrying: true) { }
        guard case .blocked(let block) = outcome, block.reason == reason else {
            return outcome
        }
        return .blocked(await makeFailedBlock(reason))
    }

    /// 使用者選的動作因為空間不夠而沒有開始；重試會再判斷一次，回到原本的選擇
    ///
    /// - Parameter requiredByteCount: 需要的位元組數
    /// - Returns: 說明需要多少空間的阻擋畫面
    func makeInsufficientSpaceOutcome(requiredByteCount: Int64) async -> Outcome {
        .blocked(await makeBlock(.insufficientSpace(requiredByteCount: requiredByteCount)))
    }
}

// MARK: - Private Method

private extension LaunchPreparation {

    /// 執行一個步驟，並把結果記進狀況
    ///
    /// - Parameters:
    ///   - step: 要執行的步驟
    ///   - facts: 目前的狀況
    func perform(_ step: LaunchStep, updating facts: inout LaunchFacts) async {
        facts.attemptedSteps.insert(step)
        switch step {
        case .openLedger:
            facts.ledgerAccess = await ledger.open()

        case .establishState:
            await preparer.establishState(from: facts.ledgerAccess)

        case .moveAside:
            facts.ledgerAccess = await preparer.moveAside() ?? facts.ledgerAccess

        case .repairLandingRecord:
            if case .established(let state) = stateStore.access, let landedAt = state.landedAt {
                await ledger.finishLanding(at: landedAt)
            }

        case .checkLedger:
            facts.isLedgerIntact = await ledger.isIntact()

        case .countLegacyOrders:
            facts.legacyOrders = await legacyOrderCount().map { .counted($0) } ?? .unreadable

        case .protectLedger:
            // 讀不到筆數時也當成沒有訂單，多留一份比清掉唯一的一份好
            if preparer.hasLedgerDirectory(), await legacyOrderCount() ?? 0 == 0 {
                preparer.setKeepsLedgerOnRebuild(true)
            }

        case .land:
            if case .readable(let status) = facts.ledgerAccess {
                facts.landingBlockReason = await landing.run(from: status)
                if facts.landingBlockReason == nil {
                    // 兩邊已經相同，共用資料庫不再是唯一有訂單的一份
                    preparer.setKeepsLedgerOnRebuild(false)
                }
                // 讀不到時沿用之前的，不可以因此移開剛用過的資料庫
                facts.ledgerAccess = await ledger.status().map { .readable($0) }
                    ?? facts.ledgerAccess
            }
        }
        facts.stateAccess = stateStore.access
    }

    /// 準備做完了，把這次啟動計入的次數歸零
    ///
    /// - Parameter isCounted: 這次啟動是否計入過；略過時不可以歸零
    func finishCounting(_ isCounted: Bool) {
        if isCounted {
            preparer.clearUnfinishedLaunches()
        }
    }

    /// 記下以 SwiftData 為主啟動的版本
    func recordLaunch() {
        do throws(MigrationStateError) {
            try stateStore.recordLaunchOnSwiftData()
        } catch {
            AppLogger.persistence.error("遷移狀態沒有更新：\(String(describing: error))")
        }
    }

    /// 組出阻擋畫面的內容
    ///
    /// - Parameter reason: 不能顯示主內容的原因
    /// - Returns: 原因與兩邊的訂單筆數
    func makeBlock(_ reason: LaunchBlockReason) async -> LaunchBlock {
        LaunchBlock(
            reason: reason,
            legacyOrderCount: await legacyOrderCount(),
            sharedOrderCount: await ledger.status()?.orderCount
        )
    }

    /// 組出使用者選的動作沒有做完時的阻擋畫面
    ///
    /// - Parameter reason: 做選擇時顯示的原因
    /// - Returns: 帶著說明的內容
    func makeFailedBlock(_ reason: LaunchBlockReason) async -> LaunchBlock {
        var block = await makeBlock(reason)
        block.hasFailedResolution = true
        return block
    }

    /// 計算 SwiftData 的訂單
    ///
    /// - Returns: 訂單筆數，讀不到時為 `nil`
    func legacyOrderCount() async -> Int? {
        do {
            return try await legacyReader.countRecords()[.order]
        } catch {
            AppLogger.persistence.error("讀不到 SwiftData 的筆數：\(String(describing: error))")
            return nil
        }
    }
}
