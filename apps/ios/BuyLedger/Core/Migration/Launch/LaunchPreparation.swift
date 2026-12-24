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

    /// 這個版本要以哪一個資料庫為主
    let buildPrimaryStore: MigrationPrimaryStore

    /// SwiftData 的資料庫是否正常開啟；沒有時讀到的是空的替代資料庫，不可以計算筆數
    let isLegacyStoreAvailable: Bool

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

    /// 改以共用資料庫為主的方式
    let switching: SwitchProcedure

    /// 以 SwiftData 現有的資料繼續的方式
    let continuation: LegacyStoreContinuation
}

// MARK: - Nested Types

extension LaunchPreparation {

    /// 準備的結果
    enum Outcome: Equatable, Sendable {

        /// 可以顯示主內容
        ///
        /// - Parameter entry: 進入主內容時的狀況
        case entered(Entry)

        /// 不能顯示主內容
        ///
        /// - Parameter block: 阻擋畫面的內容
        case blocked(LaunchBlock)

        /// SwiftData 打不開，要先復原它的檔案
        case requireLegacyStoreRecovery
    }

    /// 進入主內容時的狀況
    struct Entry: Equatable, Sendable {

        /// 共用資料庫的開啟與讀取結果
        let access: SharedLedgerAccess

        /// 這次啟動以哪一個資料庫為主，之後不再改變
        let primaryStore: MigrationPrimaryStore
    }
}

// MARK: - Computed Properties

extension LaunchPreparation {

    /// 第一個畫面使用的關卡；看狀態檔就能確定不能繼續時直接阻擋，不必等準備開始
    var initialGate: MigrationStatus.LaunchGate {
        switch stateStore.access {
        case .newerSchema:
            .blocked(LaunchBlock(reason: .newerState))

        case .established(let state)
                where !isLegacyStoreAvailable && state.primaryStore == .swiftData:
            .legacyStoreUnavailable

        case .notEstablished, .unreadable, .established:
            isLegacyStoreAvailable || buildPrimaryStore == .shared
                ? .checking
                : .legacyStoreUnavailable
        }
    }
}

// MARK: - Internal Method

extension LaunchPreparation {

    /// 準備一次；每一個步驟最多執行一次，做不成時仍會有結果
    ///
    /// - Parameters:
    ///   - isRetrying: 是否由使用者要求重試，這時各種次數與保留份數的上限放行一次
    ///   - onLengthyStep: 開始落地或切換時呼叫，之後要顯示準備中的畫面
    /// - Returns: 準備的結果
    func run(isRetrying: Bool = false, onLengthyStep: () -> Void) async -> Outcome {
        // 以共用資料庫為主的版本做完才歸零中斷的次數：重試途中又終止時，下次啟動仍不碰共用資料庫
        if isRetrying, buildPrimaryStore == .swiftData {
            preparer.clearUnfinishedLaunches()
        }
        preparer.reloadStateIfUnreadable()
        if isRetrying, buildPrimaryStore == .shared {
            forgetSwitchAttempt()
        }
        var facts = LaunchFacts(
            stateAccess: stateStore.access,
            buildPrimaryStore: buildPrimaryStore,
            isLegacyStoreAvailable: isLegacyStoreAvailable,
            isLedgerSuspended: preparer.isSuspended,
            canMoveAsideAutomatically: preparer.canMoveAsideAutomatically,
            isRetrying: isRetrying
        )
        // 到得出結果為止只計一次，途中的任何一步終止都算沒有做完
        var isCounted = false
        while true {
            switch LaunchDecision.next(for: facts) {
            case .perform(let step):
                if step.isLengthy {
                    // 落地與切換自己計次，做完之後的步驟重新計入
                    preparer.clearUnfinishedLaunches()
                    isCounted = false
                    onLengthyStep()
                } else if !isCounted, !facts.isLedgerSuspended || isRetrying,
                          preparer.hasLedgerDirectory() {
                    preparer.recordUnfinishedLaunch()
                    isCounted = true
                }
                await perform(step, updating: &facts)
                if step == .moveAsideWithoutOpening, !facts.isLedgerSuspended {
                    // 移開做完時次數已經歸零，開啟新的資料庫之前重新計入
                    isCounted = false
                }

            case .enter(let primaryStore):
                finishCounting(isCounted, facts)
                return .entered(makeEntry(with: primaryStore, facts))

            case .requireLegacyStoreRecovery:
                finishCounting(isCounted, facts)
                return .requireLegacyStoreRecovery

            case .block(let reason):
                finishCounting(isCounted, facts)
                if case .sharedUnavailable(let cause) = reason {
                    AppLogger.persistence.fault(
                        "不能使用主要來源的共用資料庫：\(String(describing: cause), privacy: .public)"
                    )
                }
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
            return .blocked(await makeUnrecordedBlock(reason))
        }

        if preparer.isSuspended {
            switch buildPrimaryStore {
            case .swiftData:
                // 之前一直在開啟時終止，這次不再碰它，由下次啟動移開
                preparer.clearUnfinishedLaunches()
                recordLaunch()
                return .entered(Entry(access: .notOpened, primaryStore: .swiftData))

            case .shared:
                // 沒有 SwiftData 的帳本可以顯示，這次就不開啟舊檔移開，接著匯入並切換
                guard await preparer.moveAsideWithoutOpening() else {
                    return .blocked(await makeBlock(.switchAborted(.moveAsideUnfinished)))
                }
            }
        }
        return await run { }
    }

    /// 把共用資料庫記為主要來源再填回 SwiftData；填到一半中斷時，下次啟動會接著做
    ///
    /// - Parameter reason: 使用者做選擇時看到的原因
    /// - Returns: 準備的結果；狀態檔寫不進去時沒有開始，維持同一個原因
    func restoreFromSharedStore(from reason: LaunchBlockReason) async -> Outcome {
        // 以共用資料庫為主的版本由對齊填回，要先看得出兩邊不同
        await preparer.coordinator.markUnverified()
        try? await switching.copyCurrencyCache() // 原因已經記錄；幣別可以重新下載，不擋還原
        do throws(MigrationStateError) {
            try await switching.recorder.record()
        } catch {
            AppLogger.persistence.error("沒有開始還原：\(String(describing: error))")
            return .blocked(await makeUnrecordedBlock(reason))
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

    /// 計算 SwiftData 的訂單
    ///
    /// - Returns: 訂單筆數，資料庫沒有開啟或讀不到時為 `nil`
    func legacyOrderCount() async -> Int? {
        guard isLegacyStoreAvailable else {
            return nil
        }
        do {
            return try await legacyReader.countRecords()[.order]
        } catch {
            AppLogger.persistence.error("讀不到 SwiftData 的筆數：\(String(describing: error))")
            return nil
        }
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

        case .moveAsideWithoutOpening:
            // 移開的那一份不會再被開啟，之後開啟的是新的資料庫
            if await preparer.moveAsideWithoutOpening() {
                facts.isLedgerSuspended = false
            }

        case .moveAside:
            if let access = await preparer.moveAside() {
                facts.ledgerAccess = access
                // 之前檢查的是移開的那一份
                facts.isLedgerIntact = nil
                facts.attemptedSteps.remove(.checkLedger)
            }
            if facts.switchOutcome == .aborted(.moveAsideUnfinished) {
                // 切換是為了保留共用資料庫才停下，移開之後可以再切換一次
                facts.switchOutcome = nil
                facts.attemptedSteps.remove(.switchPrimary)
            }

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

        case .switchPrimary:
            facts.switchOutcome = await switching.run(from: facts.ledgerAccess)
            facts.ledgerAccess = await ledger.status().map { .readable($0) } ?? facts.ledgerAccess

        case .repairSwitchRecord:
            facts.ledgerAccess = await repairSwitchRecord(after: facts.ledgerAccess)
        }
        facts.stateAccess = stateStore.access
    }

    /// 補寫切換的時間並清除沒有完成的落地；落地可能改寫了一部分 SwiftData，先記下兩邊可能不同
    ///
    /// - Parameter access: 共用資料庫的開啟與讀取結果
    /// - Returns: 補寫之後的讀取結果
    func repairSwitchRecord(after access: SharedLedgerAccess) async -> SharedLedgerAccess {
        guard case .readable(let status) = access,
              case .established(let state) = stateStore.access,
              let switchedAt = state.switchedAt ?? status.switchedAt else {
            return access
        }

        if status.landing.isUnfinished {
            // 清除之後中斷，下次啟動仍看得出要對齊
            await preparer.coordinator.markUnverified()
        }
        _ = await ledger.recordSwitch(at: switchedAt, checksum: nil)
        return await ledger.status().map { .readable($0) } ?? access
    }

    /// 記下這次啟動以哪一個資料庫為主
    ///
    /// - Parameters:
    ///   - primaryStore: 以哪一個資料庫為主
    ///   - facts: 判斷結束時的狀況
    /// - Returns: 進入主內容時的狀況
    func makeEntry(with primaryStore: MigrationPrimaryStore, _ facts: LaunchFacts) -> Entry {
        if primaryStore == .swiftData {
            recordLaunch()
        }
        return Entry(access: facts.ledgerAccess, primaryStore: primaryStore)
    }

    /// 準備做完了，把這次啟動計入的次數歸零
    ///
    /// 不開啟舊檔的移開沒有做完時不歸零：歸零之後，下次啟動會以開啟舊檔的方式接著做
    ///
    /// - Parameters:
    ///   - isCounted: 這次啟動是否計入過；略過時不可以歸零
    ///   - facts: 判斷結束時的狀況
    func finishCounting(_ isCounted: Bool, _ facts: LaunchFacts) {
        var isMoveUnfinished = false
        if facts.attemptedSteps.contains(.moveAsideWithoutOpening),
           case .established(let state) = stateStore.access {
            isMoveUnfinished = state.pendingMoveAsideDirectoryName != nil
        }
        if isCounted, !isMoveUnfinished {
            preparer.clearUnfinishedLaunches()
        }
    }

    /// 使用者重試時讓切換可以重建一次：來源和上次中止時相同時，自動的啟動不重建
    func forgetSwitchAttempt() {
        guard case .established(let state) = stateStore.access,
              state.lastSwitchAttemptSourceChecksum != nil else {
            return
        }

        do throws(MigrationStateError) {
            try stateStore.recordSwitchAttempt(sourceChecksum: nil)
        } catch {
            AppLogger.persistence.error("遷移狀態沒有更新：\(String(describing: error))")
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
            sharedOrderCount: await ledger.status()?.orderCount,
            isLegacyStoreAvailable: isLegacyStoreAvailable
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

    /// 組出使用者的選擇沒有寫進狀態檔時的阻擋畫面
    ///
    /// - Parameter reason: 做選擇時顯示的原因
    /// - Returns: 維持同一個原因並說明沒有做成；不能確定檔案的內容時改為狀態檔不能用，重試才會重新讀取
    func makeUnrecordedBlock(_ reason: LaunchBlockReason) async -> LaunchBlock {
        guard stateStore.access != .unreadable || reason == .stateFileUnavailable else {
            return await makeBlock(.stateFileUnavailable)
        }
        return await makeFailedBlock(reason)
    }
}
