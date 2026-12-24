//
//  MigrationOperations.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import OSLog

/// 執行遷移引擎交付的工作，並依兩個資料庫的紀錄決定結束後的模式
struct MigrationOperations: Sendable {

    // MARK: - Properties

    /// SwiftData 的資料庫是否正常開啟
    let isLegacyStoreAvailable: Bool

    /// 遷移狀態檔
    let stateStore: MigrationStateStore

    /// 共用資料庫
    let ledger: SharedLedger

    /// 決定之後的寫入要不要在共用資料庫重做
    let coordinator: LedgerWriteCoordinator

    /// 把 SwiftData 匯入共用資料庫的方式
    let importer: LegacyStoreImporter

    /// 比對兩個資料庫的方式
    let comparison: LedgerComparison

    /// 讀出狀態頁顯示的內容
    let reporter: MigrationReporter

    /// 遷移檔案的位置
    let locations: MigrationFileLocations

    /// 判斷今天是否比對過的曆法與時區
    let calendar: Calendar

    /// 取得目前時間，用在移開後的目錄名與每日比對
    let now: @Sendable () -> Date
}

// MARK: - Internal Method

extension MigrationOperations {

    /// 執行一件工作
    ///
    /// - Parameters:
    ///   - request: 要執行的工作
    ///   - update: 更新目前的狀態
    func perform(_ request: MigrationRequest, update: MigrationEngine.Update) async {
        switch request {
        case .prepareLedger:
            await prepareForLaunch(update)

        case .importLegacyStore:
            await importAtLaunch(update)

        case .compareStoresDaily:
            await compareIfImported(onlyWhenDue: true, update)

        case .compareStores:
            await compareIfImported(onlyWhenDue: false, update)

        case .recheck:
            await recheck(update)

        case .refreshReport:
            await publish(update)
        }
    }
}

// MARK: - Private Method

private extension MigrationOperations {

    /// 主內容出現之前的準備；兩邊可能不同時接著比對，讀完 SwiftData 的快照就讓主內容出現
    ///
    /// - Parameter update: 更新目前的狀態
    func prepareForLaunch(_ update: MigrationEngine.Update) async {
        defer {
            update { $0.gate = .ready }
        }
        guard isLegacyStoreAvailable else {
            update { $0.mode = .needsAttention(.legacyStoreUnavailable) }
            return
        }

        let access = await prepareLedger(isLaunching: true)
        let mode = makeMode(from: access)
        update { $0.mode = mode }
        guard mode == .imported else {
            return
        }
        guard await coordinator.startIfTrusted() else {
            await compareStores(update)
            return
        }
        if access.status?.shadow.startedAt == nil {
            await ledger.recordShadowStart()
        }
    }

    /// 啟動後匯入一次；已經匯入時清理沒有訂單使用的照片
    ///
    /// - Parameter update: 更新目前的狀態
    func importAtLaunch(_ update: MigrationEngine.Update) async {
        guard isLegacyStoreAvailable else {
            return
        }

        importer.removeUnfinishedBackups()
        switch makeMode(from: await ledger.open()) {
        case .imported:
            await ledger.cleanUpPhotos()

        case .notImported:
            await importLegacyStore(update)

        case .importing, .comparing, .needsAttention:
            break
        }
    }

    /// 匯入完成之後才比對，其他模式不做事
    ///
    /// - Parameters:
    ///   - onlyWhenDue: 是否只在今天還沒比對過，或兩邊可能不同時比對
    ///   - update: 更新目前的狀態
    func compareIfImported(onlyWhenDue: Bool, _ update: MigrationEngine.Update) async {
        guard isLegacyStoreAvailable else {
            return
        }

        let access = await ledger.open()
        guard makeMode(from: access) == .imported,
              !onlyWhenDue || isComparisonDue(access.status) else {
            return
        }
        await compareStores(update)
    }

    /// 不管之前失敗或中斷過幾次，再匯入或比對一次
    ///
    /// - Parameter update: 更新目前的狀態
    func recheck(_ update: MigrationEngine.Update) async {
        guard isLegacyStoreAvailable else {
            return
        }

        let mode = makeMode(from: await prepareLedger(isLaunching: false))
        let retryableModes: [MigrationMode] = [
            .notImported,
            .imported,
            .needsAttention(.repeatedFailures),
            .needsAttention(.repeatedInterruptions),
        ]
        guard retryableModes.contains(mode) else {
            await publish(update, mode: mode)
            return
        }

        await ledger.resetImportFailures()
        guard clearUnfinishedImports() else {
            await publish(update, mode: .needsAttention(.stateFileUnavailable))
            return
        }

        if makeMode(from: await ledger.open()) == .imported {
            await compareStores(update)
        } else {
            await importLegacyStore(update)
        }
    }

    /// 匯入一次
    ///
    /// - Parameter update: 更新目前的狀態
    func importLegacyStore(_ update: MigrationEngine.Update) async {
        await runCountedJob(startingAs: .importing, update) {
            await runImport()
        }
    }

    /// 比對一次，資料不同時接著重建共用資料庫
    ///
    /// - Parameter update: 更新目前的狀態
    func compareStores(_ update: MigrationEngine.Update) async {
        await runCountedJob(startingAs: .comparing, update) {
            await runComparison(update)
        }
    }

    /// 執行一件中斷太多次就要停止自動執行的工作，結束後更新模式與狀態頁的內容
    ///
    /// - Parameters:
    ///   - mode: 執行期間的模式
    ///   - update: 更新目前的狀態
    ///   - job: 要執行的工作，回傳結束後的模式；由兩個資料庫的紀錄決定時回傳 `nil`
    func runCountedJob(
        startingAs mode: MigrationMode,
        _ update: MigrationEngine.Update,
        job: () async -> MigrationMode?
    ) async {
        update { $0.mode = mode }
        let isRecorded = updateStateFile { store throws(MigrationStateError) in
            try store.recordImportStart()
        }
        guard isRecorded else {
            await publish(update, mode: .needsAttention(.stateFileUnavailable))
            return
        }

        let jobMode = await job()
        // 清不掉時只會讓下次少一次自動嘗試的機會
        _ = clearUnfinishedImports()
        if let jobMode {
            await publish(update, mode: jobMode)
        } else {
            // 要在清除次數之後才判斷，否則剛做完的這一次也算沒有結束
            await publish(update, mode: makeMode(from: await ledger.open()))
        }
    }

    /// 匯入一次，並決定之後的寫入要不要重做
    ///
    /// - Returns: 沒有開始的原因，由兩個資料庫的紀錄決定時為 `nil`
    func runImport() async -> MigrationMode? {
        switch await importer.run() {
        case .notStarted(let reason):
            // 比對之後才重建時，寫入還留在佇列
            await coordinator.stop()
            return .needsAttention(reason)

        case .ended(.completed):
            await ledger.recordShadowStart()
            return nil

        case .ended(.ledgerUnavailable):
            return .needsAttention(.sharedDatabaseUnreadable)

        case .ended(.clearRefused):
            return .needsAttention(.sharedStoreIsPrimary)

        case .ended:
            return nil
        }
    }

    /// 比對一次並記下結果；資料不同時先記下差異，再清空共用資料庫重新匯入
    ///
    /// - Parameter update: 更新目前的狀態
    /// - Returns: 結束後的模式，由兩個資料庫的紀錄決定時為 `nil`
    func runComparison(_ update: MigrationEngine.Update) async -> MigrationMode? {
        let wasShadowing = coordinator.permission == .shadow
        let baseline: LedgerWriteSnapshot<LedgerComparison.Baseline>
        let result: LedgerComparisonResult
        do throws(PersistenceError) {
            baseline = try await comparison.takeSnapshot()
            // 之後的存檔不用再等比對
            update { $0.gate = .ready }
            result = try await comparison.compare(baseline)
        } catch {
            AppLogger.persistence.error("比對時讀不出 SwiftData：\(String(describing: error))")
            if wasShadowing {
                await coordinator.resume(settlingThrough: nil)
            } else {
                await coordinator.stop()
            }
            return .needsAttention(.legacyStoreUnavailable)
        }

        let isRecorded = await ledger.recordComparison(result)
        switch result.outcome {
        case .matched, .resultMismatched:
            // 沒有記下結果時保留疑點，下次再比對一次
            await coordinator.resume(settlingThrough: isRecorded ? baseline.baseline : nil)
            await ledger.recordShadowStart()
            return .imported

        case .legacyStoreEmpty:
            await coordinator.stop()
            return .needsAttention(.legacyStoreEmpty)

        case .mismatched, .queueLost:
            guard isRecorded else {
                await coordinator.stop()
                return .needsAttention(.sharedDatabaseUnreadable)
            }
            update { $0.mode = .importing }
            return await runImport()
        }
    }

    /// 是否要做每日比對
    ///
    /// - Parameter status: 共用資料庫的遷移狀態，讀不到時為 `nil`
    /// - Returns: 今天還沒比對過，或兩邊可能不同時為 `true`
    func isComparisonDue(_ status: SharedLedgerStatus?) -> Bool {
        guard coordinator.suspicion == nil,
              let lastCheckTime = status?.shadow.lastCheckAt?.date else {
            return true
        }
        return !calendar.isDate(lastCheckTime, inSameDayAs: now())
    }

    /// 重新讀出狀態頁的內容並發布
    ///
    /// - Parameters:
    ///   - update: 更新目前的狀態
    ///   - mode: 新的模式，沒有改變時為 `nil`
    func publish(_ update: MigrationEngine.Update, mode: MigrationMode? = nil) async {
        let report = await reporter.makeReport()
        update { status in
            status.mode = mode ?? status.mode
            status.report = report
        }
    }

    /// 確認狀態檔可以使用，並把需要移開的共用資料庫移開
    ///
    /// - Parameter isLaunching: 是否在主內容出現之前，這時還沒有畫面使用共用資料庫
    /// - Returns: 共用資料庫的開啟與讀取結果
    func prepareLedger(isLaunching: Bool) async -> SharedLedgerAccess {
        var access = await ledger.open()
        do throws(MigrationStateError) {
            try stateStore.reloadIfUnreadable()
            if stateStore.access == .notEstablished, case .readable = access {
                // 先記錄再寫出狀態檔，兩者之間中斷時下次還會再記；相同的問題只留一筆
                await ledger.recordMissingStateFile()
            }
            try stateStore.establish(from: access.markers)
            try stateStore.recordLaunchOnSwiftData()
            if let directoryName = try beginMoveAside(access, isLaunching: isLaunching) {
                await coordinator.stop()
                if await ledger.moveAside(to: directoryName) {
                    try stateStore.finishMoveAside()
                }
                access = await ledger.open()
            }
        } catch {
            AppLogger.persistence.error("遷移狀態沒有更新：\(String(describing: error))")
        }
        return access
    }

    /// 需要移開共用資料庫時，先把目錄名記在狀態檔
    ///
    /// 啟動後資料庫已經開啟時只記下來，由下次啟動移開
    ///
    /// - Parameters:
    ///   - access: 共用資料庫的開啟與讀取結果
    ///   - isLaunching: 是否在主內容出現之前
    /// - Returns: 移開後的目錄名，不需要移開或現在還不能移開時為 `nil`
    /// - Throws: 狀態檔寫不進去時丟出 `MigrationStateError`
    func beginMoveAside(
        _ access: SharedLedgerAccess,
        isLaunching: Bool
    ) throws(MigrationStateError) -> String? {
        guard case .established(let state) = stateStore.access,
              state.primaryStore == .swiftData
        else {
            return nil
        }

        let canMoveNow = isLaunching || !access.isOpen
        if let directoryName = state.pendingMoveAsideDirectoryName {
            return canMoveNow ? directoryName : nil
        }

        // 份數的上限只限制自動移開，使用者要求重新檢查時不受限
        let canMoveAside = !isLaunching
            || movedAsideCopyCount() < MigrationMode.maximumMovedAsideCopies
        guard access.isBroken, canMoveAside else {
            return nil
        }

        let directoryName = locations.movedAsideDirectoryPrefix
            + now().formatted(.compactUTCTimestamp)
        try stateStore.beginMoveAside(to: directoryName, landedAt: nil)
        return canMoveNow ? directoryName : nil
    }

    /// 清除匯入與比對沒有結束的次數
    ///
    /// - Returns: 是否已經寫入
    func clearUnfinishedImports() -> Bool {
        updateStateFile { store throws(MigrationStateError) in
            try store.clearUnfinishedImports()
        }
    }

    /// 更新狀態檔，失敗時留下紀錄
    ///
    /// - Parameter update: 要做的更新
    /// - Returns: 是否已經寫入
    func updateStateFile(
        _ update: (MigrationStateStore) throws(MigrationStateError) -> Void
    ) -> Bool {
        do throws(MigrationStateError) {
            try update(stateStore)
            return true
        } catch {
            AppLogger.persistence.error("遷移狀態沒有更新：\(String(describing: error))")
            return false
        }
    }

    /// 依兩個資料庫目前的紀錄決定模式
    ///
    /// - Parameter access: 共用資料庫的開啟與讀取結果
    /// - Returns: 目前的模式
    func makeMode(from access: SharedLedgerAccess) -> MigrationMode {
        MigrationMode(
            stateAccess: stateStore.access,
            ledgerAccess: access,
            movedAsideCopyCount: movedAsideCopyCount()
        )
    }

    /// 計算移開保留的共用資料庫有幾份
    ///
    /// - Returns: 份數；讀不到目錄時當成已經達到上限，避免一直移開
    func movedAsideCopyCount() -> Int {
        do {
            return try FileManager.default
                .contentsOfDirectory(atPath: locations.rootDirectory.path)
                .count { $0.hasPrefix(locations.movedAsideDirectoryPrefix) }
        } catch {
            AppLogger.persistence.error("讀不到遷移目錄：\(String(describing: error))")
            return MigrationMode.maximumMovedAsideCopies
        }
    }
}
