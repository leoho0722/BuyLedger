//
//  LedgerPreparer.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import OSLog

/// 開啟或移開共用資料庫；動手之前先計入一次還沒做完的啟動，連續終止太多次後就不再碰它
struct LedgerPreparer: Sendable {

    // MARK: - Properties

    /// 遷移狀態檔
    let stateStore: MigrationStateStore

    /// 共用資料庫
    let ledger: SharedLedger

    /// 遷移檔案的位置
    let locations: MigrationFileLocations

    /// 取得目前時間，用在移開後的目錄名
    let now: @Sendable () -> Date

    /// 移開保留的共用資料庫達到這個數量後不再自動移開
    private let maximumMovedAsideCopies = 3
}

// MARK: - Computed Properties

extension LedgerPreparer {

    /// 之前連續太多次在準備途中終止，現在不可以開啟或移開共用資料庫
    var isSuspended: Bool {
        // 連續這麼多次啟動沒有做完準備後，不再開啟或移開共用資料庫
        let maximumUnfinishedLaunches = 3
        return (stateStore.sequences?.unfinishedLaunchCount ?? 0) >= maximumUnfinishedLaunches
    }

    /// 之前連續終止時的共用資料庫是否還在：檔案還在原本的位置，或把它移開的動作還沒做完
    var hasSuspendedLedger: Bool {
        guard isSuspended, !hasLedgerDirectory() else {
            return isSuspended
        }
        guard case .established(let state) = stateStore.access else {
            return false
        }
        return state.pendingMoveAsideDirectoryName != nil
    }

    /// 移開保留的共用資料庫有幾份；讀不到目錄時當成已經達到上限，避免一直移開
    var movedAsideCopyCount: Int {
        locations.movedAsideDirectoryNames()?.count ?? maximumMovedAsideCopies
    }

    /// 狀態檔記錄的退役；沒有，或之後又改回以 SwiftData 為主時為 `nil`
    var validRetirement: LegacyStoreRetirement? {
        guard case .established(let state) = stateStore.access, state.isLegacyStoreRetired else {
            return nil
        }
        return state.retirement
    }

    /// 保留的份數還沒到上限，不必等使用者要求就能再移開
    var canMoveAsideAutomatically: Bool {
        movedAsideCopyCount < maximumMovedAsideCopies
    }
}

// MARK: - Internal Method

extension LedgerPreparer {

    /// 共用資料庫的目錄是否存在；不存在時開啟不會建立任何檔案，也不用計入次數
    ///
    /// - Returns: 目錄存在時為 `true`
    func hasLedgerDirectory() -> Bool {
        FileManager.default.fileExists(atPath: locations.sharedDatabaseDirectory.path)
    }

    /// 開啟或移開共用資料庫之前，計入一次還沒做完的啟動
    func recordUnfinishedLaunch() {
        updateState { store throws(MigrationStateError) in
            try store.recordUnfinishedLaunch()
        }
    }

    /// 準備真的做完，或使用者要求再試一次時，把次數歸零
    func clearUnfinishedLaunches() {
        guard stateStore.sequences?.unfinishedLaunchCount ?? 0 > 0 else {
            return
        }
        updateState { store throws(MigrationStateError) in
            try store.clearUnfinishedLaunches()
        }
    }

    /// 記下重建共用資料庫時要不要先移開保留，沒有改變時不寫檔
    ///
    /// - Parameter isKept: 共用資料庫可能是唯一有訂單的一份時為 `true`；兩邊確認相同，或它已經移開時為 `false`
    /// - Returns: 是否已經記下，原本就相同時也是 `true`
    @discardableResult
    func setKeepsLedgerOnRebuild(_ isKept: Bool) -> Bool {
        guard stateStore.sequences?.keepsLedgerOnRebuild ?? false != isKept else {
            return true
        }
        return updateState { store throws(MigrationStateError) in
            try store.recordKeepsLedgerOnRebuild(isKept)
        }
    }

    /// 重建之前，把可能是唯一有訂單的共用資料庫改為移開保留；開著的資料庫由下次啟動移開
    ///
    /// 呼叫之前先確定 SwiftData 有訂單；兩邊都可能沒有訂單時要由使用者選擇，不可以移開
    ///
    /// - Returns: 現在不能重建的原因，可以就地清空時為 `nil`
    func deferRebuildIfLedgerIsKept() async -> MigrationAttentionReason? {
        guard stateStore.sequences?.keepsLedgerOnRebuild == true,
              hasLedgerDirectory(),
              await ledger.status()?.orderCount != 0 else {
            return nil
        }
        return recordMoveAside() == nil ? .stateFileUnavailable : .moveAsideUnfinished
    }

    /// 主內容出現之後取得共用資料庫的狀態；狀態檔不允許，或之前一直在開啟時終止時不開啟
    ///
    /// - Returns: 開啟與讀取的結果，沒有開啟時為 `.notOpened`
    func openIfAllowed() async -> SharedLedgerAccess {
        if let status = await ledger.status() {
            return .readable(status)
        }
        guard !isSuspended,
              case .established(let state) = stateStore.access,
              state.primaryStore == .swiftData,
              state.pendingMoveAsideDirectoryName == nil
        else {
            return .notOpened
        }
        guard hasLedgerDirectory() else {
            return .missing
        }

        recordUnfinishedLaunch()
        let access = await ledger.open()
        clearUnfinishedLaunches()
        return access
    }

    /// 沒有可用的狀態檔，或之前推斷時打不開共用資料庫時，由共用資料庫的紀錄推斷主要來源並寫出來
    ///
    /// - Parameter access: 共用資料庫的開啟與讀取結果
    func establishState(from access: SharedLedgerAccess) async {
        if stateStore.isInferenceNeeded, case .readable = access {
            // 先記錄再寫出狀態檔，兩者之間中斷時下次還會再記；相同的問題只留一筆
            await ledger.recordIssue(MigrationIssue(.migrationStateMissing))
        }
        updateState { store throws(MigrationStateError) in
            try store.establish(from: access.markers)
        }
    }

    /// 記下共用資料庫不是主要來源，以及要移開到哪個目錄；已經有進行中的移開時沿用
    ///
    /// - Parameter isConfirmed: 是否由使用者確認；沒有確認時不可以移開主要來源
    /// - Returns: 移開後的目錄名，狀態檔寫不進去時為 `nil`，這時沒有改變
    func recordMoveAside(isConfirmed: Bool = false) -> String? {
        if case .established(let state) = stateStore.access,
           let directoryName = state.pendingMoveAsideDirectoryName {
            return directoryName
        }

        let directoryName = makeMovedAsideDirectoryName()
        let isRecorded = updateState { store throws(MigrationStateError) in
            try store.beginMoveAside(to: directoryName, isConfirmed: isConfirmed)
        }
        return isRecorded ? directoryName : nil
    }

    /// 把共用資料庫移開並建立空的；目錄名先記在狀態檔，中斷後接著做同一個
    ///
    /// - Returns: 之後的開啟與讀取結果，狀態檔寫不進去時為 `nil`，這時沒有移開
    func moveAside() async -> SharedLedgerAccess? {
        guard let directoryName = recordMoveAside() else {
            return nil
        }

        if await ledger.moveAside(to: directoryName, retirement: validRetirement) {
            updateState { store throws(MigrationStateError) in
                try store.finishMoveAside()
            }
            setKeepsLedgerOnRebuild(false)
        }
        return await ledger.open()
    }

    /// 還沒有共用資料庫時建立空的；之前的中斷和它無關，次數先歸零，下次啟動才不會避開它
    ///
    /// - Returns: 之後是否可以讀寫
    func createLedger() async -> Bool {
        clearUnfinishedLaunches()
        return await ledger.openOrCreate()
    }

    /// 不開啟共用資料庫就把它移開並建立空的；整個移開做完才把中斷的次數歸零
    ///
    /// - Returns: 是否全部完成；沒有時下次以同一個目錄名接著做
    func moveAsideWithoutOpening() async -> Bool {
        guard let directoryName = recordMoveAside(),
              await ledger.moveAsideWithoutOpening(
                  to: directoryName,
                  retirement: validRetirement
              ) else {
            return false
        }
        let isFinished = updateState { store throws(MigrationStateError) in
            try store.finishMoveAside()
        }
        guard isFinished else {
            return false
        }
        setKeepsLedgerOnRebuild(false)
        clearUnfinishedLaunches()
        return true
    }

    /// 之前讀不到狀態檔時再讀一次
    func reloadStateIfUnreadable() {
        updateState { store throws(MigrationStateError) in
            try store.reloadIfUnreadable()
        }
    }

    /// 產生移開後的目錄名
    ///
    /// - Returns: 帶著目前時間的目錄名
    func makeMovedAsideDirectoryName() -> String {
        locations.movedAsideDirectoryPrefix + now().formatted(.compactUTCTimestamp)
    }
}

// MARK: - Private Method

private extension LedgerPreparer {

    /// 更新狀態檔或序號檔，失敗時留下紀錄
    ///
    /// - Parameter update: 要做的更新
    /// - Returns: 是否已經寫入
    @discardableResult
    func updateState(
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
}
