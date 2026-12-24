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

    /// 移開共用資料庫之前，以它停止重做寫入
    let coordinator: LedgerWriteCoordinator

    /// 把 SwiftData 匯入共用資料庫的方式
    let importer: LegacyStoreImporter

    /// 遷移檔案的位置
    let locations: MigrationFileLocations

    /// 取得目前時間，用在移開後的目錄名
    let now: @Sendable () -> Date
}

// MARK: - Internal Method

extension MigrationOperations {

    /// 執行一件工作
    ///
    /// - Parameters:
    ///   - request: 要執行的工作
    ///   - updateMode: 執行中更新模式
    /// - Returns: 結束後的模式
    func perform(
        _ request: MigrationRequest,
        updateMode: @Sendable (MigrationMode) -> Void
    ) async -> MigrationMode {
        guard isLegacyStoreAvailable else {
            return .needsAttention(.legacyStoreUnavailable)
        }

        switch request {
        case .prepareLedger:
            return await prepareLedger(isLaunching: true)

        case .importLegacyStore:
            importer.removeUnfinishedBackups()
            let mode = makeMode(from: await ledger.open())
            if mode == .imported {
                await ledger.cleanUpPhotos()
            }
            return await importLegacyStore(when: mode, updateMode: updateMode)

        case .recheck:
            updateMode(.importing)
            let mode = await prepareLedger(isLaunching: false)
            let retryableModes: [MigrationMode] = [
                .notImported,
                .needsAttention(.repeatedFailures),
                .needsAttention(.repeatedInterruptions),
            ]
            guard retryableModes.contains(mode) else {
                return mode
            }

            await ledger.resetImportFailures()
            let isCleared = updateStateFile { store throws(MigrationStateError) in
                try store.clearUnfinishedImports()
            }
            guard isCleared else {
                return .needsAttention(.stateFileUnavailable)
            }

            return await importLegacyStore(
                when: makeMode(from: await ledger.open()),
                updateMode: updateMode
            )
        }
    }
}

// MARK: - Private Method

private extension MigrationOperations {

    /// 確認狀態檔可以使用，並把需要移開的共用資料庫移開
    ///
    /// - Parameter isLaunching: 是否在根畫面出現之前，這時還沒有畫面使用共用資料庫
    /// - Returns: 結束後的模式
    func prepareLedger(isLaunching: Bool) async -> MigrationMode {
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
        return makeMode(from: access)
    }

    /// 需要移開共用資料庫時，先把目錄名記在狀態檔
    ///
    /// 啟動後資料庫已經開啟時只記下來，由下次啟動移開
    ///
    /// - Parameters:
    ///   - access: 共用資料庫的開啟與讀取結果
    ///   - isLaunching: 是否在根畫面出現之前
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

    /// 還沒匯入時匯入一次
    ///
    /// - Parameters:
    ///   - mode: 目前的模式，還沒匯入以外的模式都直接回傳
    ///   - updateMode: 執行中更新模式
    /// - Returns: 結束後的模式
    func importLegacyStore(
        when mode: MigrationMode,
        updateMode: @Sendable (MigrationMode) -> Void
    ) async -> MigrationMode {
        guard mode == .notImported else {
            return mode
        }

        updateMode(.importing)
        let isRecorded = updateStateFile { store throws(MigrationStateError) in
            try store.recordImportStart()
        }
        guard isRecorded else {
            return .needsAttention(.stateFileUnavailable)
        }

        let attempt = await importer.run()
        // 清不掉時只會讓下次少一次自動嘗試的機會
        _ = updateStateFile { store throws(MigrationStateError) in
            try store.clearUnfinishedImports()
        }
        switch attempt {
        case .notStarted(let reason):
            return .needsAttention(reason)

        case .ended(.ledgerUnavailable):
            return .needsAttention(.sharedDatabaseUnreadable)

        case .ended(.clearRefused):
            return .needsAttention(.sharedStoreIsPrimary)

        case .ended:
            return makeMode(from: await ledger.open())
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
