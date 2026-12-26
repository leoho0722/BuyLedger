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

    /// 開啟與移開共用資料庫的方式
    let preparer: LedgerPreparer

    /// 主內容出現之前的準備
    let launch: LaunchPreparation

    /// 決定之後的寫入要不要在共用資料庫重做
    let coordinator: LedgerWriteCoordinator

    /// 把 SwiftData 匯入共用資料庫的方式
    let importer: LegacyStoreImporter

    /// 比對兩個資料庫的方式
    let comparison: LedgerComparison

    /// 以共用資料庫為主時，比對並對齊 SwiftData 的方式
    let alignment: AlignmentProcedure

    /// 對照兩邊公式的方式
    let formulaCheck: FormulaCheck

    /// 讀出狀態頁顯示的內容
    let reporter: MigrationReporter

    /// 判斷今天是否比對過的曆法與時區
    let calendar: Calendar

    /// 取得目前時間，用來判斷今天是否比對過
    let now: @Sendable () -> Date

    /// 記錄一件工作的摘要
    let recordSummary: @Sendable (MigrationSummary) -> Void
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

        case .resolveBlock(let resolution, let reason):
            await resolveBlock(resolution, from: reason, update)

        case .importLegacyStore:
            await importAtLaunch(update)

        case .compareStoresDaily:
            await compareIfImported(onlyWhenDue: true, update)

        case .compareStores:
            await compareIfImported(onlyWhenDue: false, update)

        case .checkFormulas:
            await checkFormulas(update)

        case .recheck:
            await recheck(update)

        case .refreshReport:
            await publish(update)
        }
    }
}

// MARK: - Private Method

private extension MigrationOperations {

    /// 主內容出現之前的準備
    ///
    /// - Parameter update: 更新目前的狀態
    func prepareForLaunch(_ update: MigrationEngine.Update) async {
        // 以共用資料庫為主時，SwiftData 打不開也可以使用
        guard isLegacyStoreAvailable || launch.buildPrimaryStore == .shared else {
            requireLegacyStoreRecovery(update)
            return
        }

        let outcome = await launch.run {
            update { $0.gate = .preparing }
        }
        await finishLaunch(outcome, update)
    }

    /// 執行使用者在阻擋畫面選的動作，再判斷一次能不能顯示主內容
    ///
    /// - Parameters:
    ///   - resolution: 選擇的動作
    ///   - reason: 做選擇時畫面顯示的原因
    ///   - update: 更新目前的狀態
    func resolveBlock(
        _ resolution: LaunchResolution,
        from reason: LaunchBlockReason,
        _ update: MigrationEngine.Update
    ) async {
        update { $0.gate = .preparing }
        let outcome: LaunchPreparation.Outcome
        switch resolution {
        case .retry, .recoverLegacyStore:
            // 復原由畫面完成，之後要重新啟動；送到這裡時只再判斷一次
            outcome = await launch.run(isRetrying: true) { }

        case .continueWithLegacyStore:
            outcome = await launch.continueWithLegacyStore(from: reason)

        case .restoreFromSharedStore:
            outcome = await launch.restoreFromSharedStore(from: reason)

        case .continueEmpty:
            outcome = await continueEmpty(from: reason, update)
        }
        await finishLaunch(outcome, update)
    }

    /// 使用者同意維持沒有訂單：匯入空的 SwiftData，共用資料庫原本的訂單會清除
    ///
    /// - Parameters:
    ///   - reason: 做選擇時畫面顯示的原因
    ///   - update: 更新目前的狀態
    /// - Returns: 準備的結果；空間不夠時說明需要多少，其他原因沒有做成時維持同一個原因
    func continueEmpty(
        from reason: LaunchBlockReason,
        _ update: MigrationEngine.Update
    ) async -> LaunchPreparation.Outcome {
        var importMode: MigrationMode?
        await runCountedJob(startingAs: .importing, update) {
            importMode = await runImport(allowsEmptyLegacyStore: true)
            return importMode
        }
        if importMode?.attentionReason == .insufficientSpace, let storeFile = importer.storeFile {
            return await launch.makeInsufficientSpaceOutcome(
                requiredByteCount: storeFile.requiredByteCountForImport
            )
        }
        return await launch.checkAgain(after: reason)
    }

    /// 顯示阻擋畫面或主內容；兩邊可能不同時接著比對，讀完 SwiftData 的快照就讓主內容出現
    ///
    /// - Parameters:
    ///   - outcome: 準備的結果
    ///   - update: 更新目前的狀態
    func finishLaunch(
        _ outcome: LaunchPreparation.Outcome,
        _ update: MigrationEngine.Update
    ) async {
        let entry: LaunchPreparation.Entry
        switch outcome {
        case .entered(let enteredEntry):
            entry = enteredEntry

        case .blocked(let block):
            let mode: MigrationMode
            switch block.reason {
            case .switchAborted(let reason):
                // 狀態頁要顯示和阻擋畫面相同的原因
                mode = .needsAttention(reason)

            case .legacyStoreEmpty:
                // 等使用者選擇時共用資料庫是好的，不能說成一直中斷
                mode = .needsAttention(.legacyStoreEmpty)

            case .newerState, .stateFileUnavailable, .insufficientSpace, .sharedUnavailable,
                 .landingFailed:
                mode = makeMode(from: .notOpened)
            }
            if !isLegacyStoreAvailable {
                // 之後可能復原成空的，也可能直接恢復，下次開得起來時要先對齊
                await coordinator.markUnverified()
            }
            update { status in
                status.mode = mode
                status.gate = .blocked(block)
            }
            return

        case .requireLegacyStoreRecovery:
            requireLegacyStoreRecovery(update)
            return
        }
        guard isLegacyStoreAvailable || entry.primaryStore == .shared else {
            requireLegacyStoreRecovery(update)
            return
        }

        defer {
            update { $0.gate = .ready }
        }
        // 方向只在主內容出現之前決定一次
        await coordinator.use(entry.primaryStore)
        let mode = makeMode(for: entry)
        update { $0.mode = mode }
        guard entry.primaryStore == .swiftData else {
            await startWritingBack(update, status: entry.access.status, mode: mode)
            return
        }

        switch mode {
        case .imported:
            guard await coordinator.startIfTrusted() else {
                await compareStores(update)
                return
            }
            if entry.access.status?.shadow.startedAt == nil {
                await ledger.recordShadowStart()
            }

        case .notImported, .importing, .comparing, .sharedPrimary, .needsAttention:
            break
        }
    }

    /// SwiftData 是主要來源卻打不開：不顯示主內容，由使用者復原它的檔案
    ///
    /// - Parameter update: 更新目前的狀態
    func requireLegacyStoreRecovery(_ update: MigrationEngine.Update) {
        update { status in
            status.mode = .needsAttention(.legacyStoreUnavailable)
            status.gate = .legacyStoreUnavailable
        }
    }

    /// 以共用資料庫為主時，開始把寫入寫回 SwiftData；兩邊可能不同或上次對齊沒有做完時，先比對並對齊，
    /// SwiftData 打不開時這次啟動都不寫回
    ///
    /// - Parameters:
    ///   - update: 更新目前的狀態
    ///   - status: 共用資料庫的遷移狀態，讀不到時為 `nil`
    ///   - mode: 進入主內容時的模式；對齊連續太多次沒有結束時不再自動執行
    func startWritingBack(
        _ update: MigrationEngine.Update,
        status: SharedLedgerStatus?,
        mode: MigrationMode
    ) async {
        guard isLegacyStoreAvailable else {
            AppLogger.persistence.fault("SwiftData 打不開，這次啟動的寫入只存進共用資料庫")
            // 下次開得起來時要先對齊，這次沒有寫入也一樣：打不開的原因可能改變了內容
            await coordinator.markUnverified()
            return
        }
        guard mode != .needsAttention(.repeatedInterruptions) else {
            return
        }
        if status?.alignmentBackupName == nil, await coordinator.startIfTrusted() {
            // 匯入後直接切換時還沒有記過
            if status?.shadow.startedAt == nil {
                await ledger.recordShadowStart()
            }
            return
        }
        await alignStores(update, photoCheck: .size)
    }

    /// 啟動後匯入一次；已經匯入時清理沒有訂單使用的照片
    ///
    /// - Parameter update: 更新目前的狀態
    func importAtLaunch(_ update: MigrationEngine.Update) async {
        guard isLegacyStoreAvailable else {
            return
        }

        importer.removeUnfinishedBackups()
        guard coordinator.primaryStore == .swiftData else {
            await ledger.cleanUpPhotos()
            return
        }

        switch makeMode(from: await preparer.currentAccess()) {
        case .imported:
            await ledger.cleanUpPhotos()

        case .notImported:
            await importLegacyStore(update)

        case .importing, .comparing, .sharedPrimary, .needsAttention:
            break
        }
    }

    /// 匯入完成之後才比對，其他模式不做事；以共用資料庫為主時，寫回停止之後也不比對
    ///
    /// - Parameters:
    ///   - onlyWhenDue: 是否只在今天還沒比對過，或兩邊可能不同時比對
    ///   - update: 更新目前的狀態
    func compareIfImported(onlyWhenDue: Bool, _ update: MigrationEngine.Update) async {
        guard isLegacyStoreAvailable else {
            return
        }

        let access = await preparer.currentAccess()
        guard !onlyWhenDue || isComparisonDue(access.status) else {
            return
        }
        switch coordinator.primaryStore {
        case .swiftData:
            if makeMode(from: access) == .imported {
                await compareStores(update)
            }

        case .shared:
            if coordinator.permission != .primaryOnly {
                await alignStores(update, photoCheck: onlyWhenDue ? .size : .content)
            }
        }
    }

    /// 匯入完成或已經切換之後，讀出 SwiftData 的訂單並對照公式，其他模式不做事
    ///
    /// - Parameter update: 更新目前的狀態
    func checkFormulas(_ update: MigrationEngine.Update) async {
        let isImported = makeMode(from: await preparer.currentAccess()) == .imported
        guard isLegacyStoreAvailable, isImported || coordinator.primaryStore == .shared else {
            return
        }

        await runCountedJob(startingAs: .comparing, update) {
            do throws(PersistenceError) {
                await formulaCheck.run(on: try await comparison.legacyReader.readRows().orders)
                return nil
            } catch {
                AppLogger.persistence.error("對照公式時讀不出 SwiftData：\(String(describing: error))")
                return .needsAttention(.legacyStoreUnavailable)
            }
        }
    }

    /// 不管之前失敗或中斷過幾次，再匯入或比對一次
    ///
    /// - Parameter update: 更新目前的狀態
    func recheck(_ update: MigrationEngine.Update) async {
        guard isLegacyStoreAvailable else {
            return
        }
        guard coordinator.primaryStore == .swiftData else {
            guard allowAutomaticRetry() else {
                await publish(update, mode: .needsAttention(.stateFileUnavailable))
                return
            }
            await alignStores(update, photoCheck: .content)
            return
        }

        let mode = makeMode(
            from: await preparer.prepareAgain(countLegacyOrders: launch.legacyOrderCount)
        )
        let retryableModes: [MigrationMode] = [
            .notImported,
            .imported,
            .needsAttention(.repeatedFailures),
            .needsAttention(.repeatedInterruptions),
            .needsAttention(.switchAborted),
        ]
        guard retryableModes.contains(mode) else {
            await publish(update, mode: mode)
            return
        }

        await ledger.resetImportFailures()
        guard allowAutomaticRetry() else {
            await publish(update, mode: .needsAttention(.stateFileUnavailable))
            return
        }

        if makeMode(from: await preparer.currentAccess()) == .imported {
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

    /// 以共用資料庫為主時比對一次，資料不同時對齊 SwiftData
    ///
    /// - Parameters:
    ///   - update: 更新目前的狀態
    ///   - photoCheck: 檢查共用資料庫照片檔的方式；讀過內容比較久，只在有人要求或寫入的結果不同時使用
    func alignStores(
        _ update: MigrationEngine.Update,
        photoCheck: SharedLedgerReader.PhotoCheck
    ) async {
        await runCountedJob(startingAs: .comparing, update) {
            let outcome = await alignment.run(photoCheck: photoCheck) {
                // 之後的存檔不用再等比對
                update { $0.gate = .ready }
            }
            switch outcome {
            case .matched(let orderIDs):
                return orderIDs.isEmpty ? .sharedPrimary : .needsAttention(.photosMissing)

            case .stopped(let failure):
                return .needsAttention(failure.attentionReason)
            }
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
            await publish(update, mode: makeMode(from: await preparer.currentAccess()))
        }
    }

    /// 匯入一次，並決定之後的寫入要不要重做
    ///
    /// - Parameter allowsEmptyLegacyStore: 使用者是否已經同意維持沒有訂單
    /// - Returns: 沒有開始的原因，由兩個資料庫的紀錄決定時為 `nil`
    func runImport(allowsEmptyLegacyStore: Bool = false) async -> MigrationMode? {
        let attempt = await importer.run(allowsEmptyLegacyStore: allowsEmptyLegacyStore)
        switch attempt {
        case .notStarted:
            // 比對之後才重建時，寫入還留在佇列
            await coordinator.stop()

        case .ended(.completed):
            preparer.setKeepsLedgerOnRebuild(false)
            if launch.buildPrimaryStore == .shared {
                // 還沒切換時只寫 SwiftData，下次啟動再切換
                await coordinator.stop()
            } else {
                await ledger.recordShadowStart()
            }

        case .ended:
            break
        }
        return attempt.stopReason.map { .needsAttention($0) }
    }

    /// 比對一次並記下結果，存檔恢復之後再以同一份快照對照公式，最後記錄摘要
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

        let mode = await finishComparison(result, through: baseline.baseline, update)
        let legacyLedger = baseline.content.ledger
        await formulaCheck.run(on: legacyLedger.orders)
        recordSummary(
            .compared(
                MigrationComparisonSummary(
                    result: result,
                    recordCounts: legacyLedger.recordCounts,
                    status: await ledger.status(),
                    at: now()
                )
            )
        )
        return mode
    }

    /// 記下比對的結果；資料不同時先記下差異，再清空共用資料庫重新匯入
    ///
    /// - Parameters:
    ///   - result: 比對的結果
    ///   - baseline: 快照包含到哪一筆寫入
    ///   - update: 更新目前的狀態
    /// - Returns: 結束後的模式，由兩個資料庫的紀錄決定時為 `nil`
    func finishComparison(
        _ result: LedgerComparisonResult,
        through baseline: Int64,
        _ update: MigrationEngine.Update
    ) async -> MigrationMode? {
        let isRecorded = await ledger.recordComparison(result)
        switch result.outcome {
        case .matched, .resultMismatched:
            // 沒有記下結果時保留疑點，下次再比對一次
            await coordinator.resume(settlingThrough: isRecorded ? baseline : nil)
            preparer.setKeepsLedgerOnRebuild(false)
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

    /// 清除匯入與比對沒有結束的次數
    ///
    /// - Returns: 是否已經寫入
    func clearUnfinishedImports() -> Bool {
        updateStateFile { store throws(MigrationStateError) in
            try store.clearUnfinishedImports()
        }
    }

    /// 讓之後的啟動再自動嘗試：次數歸零，資料和上次切換中止時相同也再重建
    ///
    /// - Returns: 是否已經寫入
    func allowAutomaticRetry() -> Bool {
        updateStateFile { store throws(MigrationStateError) in
            try store.clearUnfinishedImports()
            try store.recordSwitchAttempt(sourceChecksum: nil)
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

    /// 進入主內容時的模式
    ///
    /// - Parameter entry: 進入主內容時的狀況
    /// - Returns: 不能寫回時顯示原因，其他情況由兩個資料庫的紀錄決定
    func makeMode(for entry: LaunchPreparation.Entry) -> MigrationMode {
        guard isLegacyStoreAvailable else {
            return .needsAttention(.writeBackUnavailable)
        }
        return makeMode(from: entry.access)
    }

    /// 依兩個資料庫目前的紀錄決定模式
    ///
    /// - Parameter access: 共用資料庫的開啟與讀取結果
    /// - Returns: 目前的模式
    func makeMode(from access: SharedLedgerAccess) -> MigrationMode {
        MigrationMode(
            stateAccess: stateStore.access,
            ledgerAccess: access,
            movedAsideCopyCount: preparer.movedAsideCopyCount,
            buildPrimaryStore: launch.buildPrimaryStore
        )
    }
}
