//
//  LaunchPreparation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import OSLog

/// 主內容出現之前的準備：重複「看狀況、決定下一步、執行」，直到可以顯示主內容或必須由使用者決定
struct LaunchPreparation: Sendable {

    // MARK: - Properties

    /// 切換之前使用的 SwiftData；只有要匯入時才開啟
    let legacyStore: LegacyStore

    /// 遷移狀態檔
    let stateStore: MigrationStateStore

    /// 開啟與移開共用資料庫的方式
    let preparer: LedgerPreparer

    /// 共用資料庫
    let ledger: SharedLedger

    /// 計算 SwiftData 的訂單
    let legacyReader: LegacyLedgerReader

    /// 改以共用資料庫為主的方式
    let switching: SwitchProcedure

    /// 取得目前時間，用在保留的檔案名稱
    let now: @Sendable () -> Date
}

// MARK: - Nested Types

extension LaunchPreparation {

    /// 準備的結果
    enum Outcome: Equatable, Sendable {

        /// 可以以共用資料庫顯示主內容
        ///
        /// - Parameter access: 共用資料庫的開啟與讀取結果
        case entered(SharedLedgerAccess)

        /// 不能顯示主內容
        ///
        /// - Parameter block: 阻擋畫面的內容
        case blocked(LaunchBlock)

        /// SwiftData 打不開，要先復原它的檔案
        case requireLegacyStoreRecovery
    }
}

// MARK: - Computed Properties

extension LaunchPreparation {

    /// 第一個畫面使用的關卡；看狀態檔就能確定不能繼續時直接阻擋，不必等準備開始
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
    ///   - allowances: 使用者選了處置之後放行一次的事，自動的啟動沒有任何一項
    ///   - onLengthyStep: 開始切換時呼叫，之後要顯示準備中的畫面
    /// - Returns: 準備的結果
    func run(
        allowing allowances: LaunchAllowances = LaunchAllowances(),
        onLengthyStep: () -> Void = {}
    ) async -> Outcome {
        preparer.reloadStateIfUnreadable()
        if allowances.canRebuildUnchangedSource {
            forgetMismatch()
        }
        // 重試時也做完才歸零中斷的次數：途中又終止時，下次啟動仍不碰共用資料庫
        var conditions = LaunchConditions(
            stateAccess: stateStore.access,
            legacyStore: legacyStore.access,
            hasWriteBackRecord: stateStore.sequences?.hasWriteBackRecord ?? false,
            isLedgerSuspended: preparer.hasSuspendedLedger,
            canMoveAsideAutomatically: preparer.canMoveAsideAutomatically,
            allowances: allowances
        )
        // 到得出結果為止只計一次，途中的任何一步終止都算沒有做完
        var isCounted = false
        while true {
            switch LaunchDecider(conditions: conditions).decide() {
            case .perform(let step):
                if step.isLengthy {
                    // 切換自己計次，做完之後的步驟重新計入
                    preparer.clearUnfinishedLaunches()
                    isCounted = false
                    onLengthyStep()
                } else if !isCounted, step.usesLedger, conditions.canOpenLedger,
                          preparer.hasLedgerDirectory() {
                    preparer.recordUnfinishedLaunch()
                    isCounted = true
                }
                await perform(step, updating: &conditions)
                if step == .moveAsideWithoutOpening, !conditions.isLedgerSuspended {
                    // 移開做完時次數已經歸零，開啟新的資料庫之前重新計入
                    isCounted = false
                }

            case .enter:
                finishCounting(isCounted, conditions)
                return .entered(conditions.ledgerAccess)

            case .requireLegacyStoreRecovery:
                finishCounting(isCounted, conditions)
                return .requireLegacyStoreRecovery

            case .block(let reason):
                finishCounting(isCounted, conditions)
                if case .sharedUnavailable(let cause) = reason {
                    AppLogger.persistence.fault(
                        "不能使用共用資料庫：\(String(describing: cause), privacy: .public)"
                    )
                }
                return .blocked(await makeBlock(reason))
            }
        }
    }

    /// 計算 SwiftData 的訂單，不會因此開啟它
    ///
    /// - Returns: 訂單筆數，資料庫沒有開啟或讀不到時為 `nil`
    func legacyOrderCount() async -> Int? {
        guard legacyStore.access == .opened else {
            return nil
        }
        do {
            return try await legacyReader.countRecords()[.order]
        } catch {
            AppLogger.persistence.error("讀不到 SwiftData 的筆數：\(String(describing: error))")
            return nil
        }
    }

    /// 使用者選了處置時讓切換可以重建一次：來源和上次中止時相同時，自動的啟動不重建
    ///
    /// - Note: 先寫進狀態檔，途中終止時，下次自動的啟動也會重建一次；寫不進去時這次不重建
    func forgetMismatch() {
        guard case .established(let state) = stateStore.access,
              state.lastMismatchedLegacyChecksum != nil else {
            return
        }

        do throws(MigrationStateError) {
            try stateStore.clearMismatch()
        } catch {
            AppLogger.persistence.error("遷移狀態沒有更新：\(String(describing: error))")
        }
    }

    /// 組出阻擋畫面的內容
    ///
    /// - Parameter reason: 不能顯示主內容的原因
    /// - Returns: 原因、SwiftData 的狀況與共用資料庫的訂單筆數
    func makeBlock(_ reason: LaunchBlockReason) async -> LaunchBlock {
        let status = await ledger.status()
        return LaunchBlock(
            reason: reason,
            legacyStore: await makeLegacyStoreSummary(status: status),
            sharedOrderCount: status?.orderCount
        )
    }
}

// MARK: - Private Method

private extension LaunchPreparation {

    /// 執行一個步驟，並把結果記進條件
    ///
    /// - Parameters:
    ///   - step: 要執行的步驟
    ///   - conditions: 目前的條件
    func perform(_ step: LaunchStep, updating conditions: inout LaunchConditions) async {
        conditions.attemptedSteps.insert(step)
        switch step {
        case .openLedger:
            conditions.ledgerAccess = await ledger.open()

        case .establishState:
            await preparer.establishState(from: conditions.ledgerAccess)

        case .moveAsideWithoutOpening:
            // 移開的那一份不會再被開啟，之後開啟的是新的資料庫
            if await preparer.moveAsideWithoutOpening() {
                conditions.isLedgerSuspended = false
            }

        case .moveAside:
            await moveLedgerAside(updating: &conditions)

        case .createLedger:
            _ = await preparer.createLedger()
            conditions.ledgerAccess = await ledger.open()

        case .recordNewInstallation:
            await switching.recorder.recordNewInstallation()
            conditions.ledgerAccess = await ledger.status().map { .readable($0) }
                ?? conditions.ledgerAccess

        case .openLegacyStore:
            conditions.legacyStore = legacyStore.open()

        case .repairLandingRecord:
            if case .established(let state) = stateStore.access, let landedAt = state.landedAt {
                await ledger.recordLanding(at: landedAt)
            }

        case .checkLedger:
            conditions.ledgerIntegrity = await ledger.isIntact() ? .intact : .damaged

        case .countLegacyOrders:
            conditions.legacyOrders = await legacyOrderCount().map { .counted($0) } ?? .unreadable

        case .protectLedger:
            // 讀不到筆數時也當成沒有訂單，多留一份比清掉唯一的一份好
            if conditions.legacyOrders.count ?? 0 == 0 {
                preparer.setKeepsLedgerOnRebuild(true)
            }

        case .switchPrimary:
            conditions.switchOutcome = await switching.run(from: conditions.ledgerAccess)
            // 讀不到時沿用之前的，不可以因此移開剛用過的資料庫
            conditions.ledgerAccess = await ledger.status().map { .readable($0) }
                ?? conditions.ledgerAccess

        case .retireLegacyStore:
            if case .readable(let status) = conditions.ledgerAccess {
                switching.recorder.recordRetirement(status: status)
            }

        case .repairSwitchRecord:
            await switching.recorder.recordSwitchInLedger(checksum: nil)
            conditions.ledgerAccess = await ledger.status().map { .readable($0) }
                ?? conditions.ledgerAccess
        }
        conditions.stateAccess = stateStore.access
        conditions.hasWriteBackRecord = stateStore.sequences?.hasWriteBackRecord ?? false
    }

    /// 移開共用資料庫並建立空的，之後看的是新的那一份
    ///
    /// - Parameter conditions: 目前的條件
    func moveLedgerAside(updating conditions: inout LaunchConditions) async {
        if let access = await preparer.moveAside() {
            conditions.ledgerAccess = access
            // 之前檢查的是移開的那一份
            conditions.ledgerIntegrity = .unchecked
            conditions.attemptedSteps.remove(.checkLedger)
        }
        if conditions.switchOutcome == .aborted(.moveAsideUnfinished) {
            // 切換是為了保留共用資料庫才停下，移開之後可以再切換一次
            conditions.switchOutcome = nil
            conditions.attemptedSteps.remove(.switchPrimary)
        }
    }

    /// 準備做完了，把這次啟動計入的次數歸零
    ///
    /// 不開啟舊檔的移開沒有做完時不歸零：歸零之後，下次啟動會以開啟舊檔的方式接著做
    ///
    /// - Parameters:
    ///   - isCounted: 這次啟動是否計入過；略過時不可以歸零
    ///   - conditions: 判斷結束時的條件
    func finishCounting(_ isCounted: Bool, _ conditions: LaunchConditions) {
        // 看步驟的結果，不看狀態檔：目錄名寫不進去時，狀態檔看起來像沒有移開過
        let isMoveUnfinished = conditions.attemptedSteps.contains(.moveAsideWithoutOpening)
            && conditions.isLedgerSuspended
        if isCounted, !isMoveUnfinished {
            preparer.clearUnfinishedLaunches()
        }
    }

    /// 說明 SwiftData 的狀況，不會因此開啟它
    ///
    /// - Parameter status: 共用資料庫的遷移狀態，沒有開啟或讀不到時為 `nil`
    /// - Returns: 沒有狀態檔可用時，由共用資料庫的紀錄判斷有沒有退役
    func makeLegacyStoreSummary(status: SharedLedgerStatus?) async -> LegacyStoreSummary {
        var retirement = preparer.validRetirement
        switch stateStore.access {
        case .notEstablished, .unreadable:
            retirement = status?.retirement
                .flatMap { $0.isValid(landedAt: status?.landedAt) ? $0 : nil }

        case .established, .newerSchema:
            break
        }
        if let retirement {
            return .retired(dataThrough: retirement.dataThrough, isStored: legacyStore.hasStore)
        }
        guard legacyStore.access != .missing else {
            return .missing
        }
        return .pending(orderCount: await legacyOrderCount())
    }
}
