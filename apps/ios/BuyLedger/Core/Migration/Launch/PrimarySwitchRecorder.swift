//
//  PrimarySwitchRecorder.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import OSLog

/// 記下改用共用資料庫為主，以及 SwiftData 就此退役
///
/// 狀態檔是唯一分界，寫好之後中斷也以共用資料庫為主；之後才寫進共用資料庫，最後刪除之前的版本寫回的序號
struct PrimarySwitchRecorder: Sendable {

    // MARK: - Properties

    /// 遷移狀態檔
    let stateStore: MigrationStateStore

    /// 共用資料庫
    let ledger: SharedLedger

    /// 取得目前時間
    let now: @Sendable () -> Date
}

// MARK: - Internal Method

extension PrimarySwitchRecorder {

    /// 在狀態檔記下切換與退役；時間晚於兩邊記錄的改回以 SwiftData 為主的時間，狀態檔遺失時才推斷得出已經切換
    ///
    /// 裝置時間往回調過時也不早於上次比對相同的時間，否則下次啟動會當成退役之後又寫入過 SwiftData
    ///
    /// - Parameter extent: SwiftData 的資料截至什麼時候，預設是剛確認兩邊相同
    /// - Throws: 沒有可改寫的狀態檔或寫檔失敗時丟出 `MigrationStateError`
    func recordSwitch(
        legacyData extent: LegacyDataExtent = .upToSwitch
    ) async throws(MigrationStateError) {
        let status = await ledger.status()
        var landingTimes = [status?.landedAt]
        if case .established(let state) = stateStore.access {
            landingTimes.append(state.landedAt)
        }
        let currentTime = EpochMilliseconds(now())
        let switchedAt = max(currentTime, status?.lastMatchedAt ?? currentTime)
            .later(than: landingTimes.compactMap(\.self))
        let dataThrough: EpochMilliseconds?
        switch extent {
        case .upToSwitch:
            dataThrough = switchedAt

        case .through(let time):
            dataThrough = time

        case .noStore:
            dataThrough = nil
        }
        try stateStore.recordSwitch(at: switchedAt, legacyDataThrough: dataThrough)
    }

    /// 新安裝以空的共用資料庫為主：先在它裡面記下這台裝置沒有 SwiftData，再改寫狀態檔
    ///
    /// 順序顛倒時中斷會留下以沒有完成標記的帳本為主的狀態；寫不進去時下次啟動重做
    func recordNewInstallation() async {
        guard await ledger.markLegacyStoreAbsent() else {
            return
        }

        do throws(MigrationStateError) {
            try await recordSwitch(legacyData: .noStore)
        } catch {
            AppLogger.persistence.error("遷移狀態沒有更新：\(String(describing: error))")
        }
    }

    /// 仍會寫回的版本用過的裝置：在狀態檔記下從現在起不再寫回，以及 SwiftData 的資料截至什麼時候
    ///
    /// 時間晚於最近一次切換、比對與改回以 SwiftData 為主的時間，才不會被當成更早的退役；寫不進去時狀態檔不變
    ///
    /// - Parameter status: 共用資料庫的遷移狀態，它的統計與序號檔都還沒有清除
    func recordRetirement(status: SharedLedgerStatus) {
        guard case .established(let state) = stateStore.access,
              let lastMatchedAt = status.lastMatchedAt else {
            return
        }

        let stoppedAt = EpochMilliseconds(now())
            .later(than: [state.switchedAt, state.landedAt, lastMatchedAt].compactMap(\.self))
        let isBehind = findLag(status: status) != nil
        updateStateFile { store throws(MigrationStateError) in
            try store.recordRetirement(
                LegacyStoreRetirement(
                    stoppedAt: stoppedAt,
                    dataThrough: isBehind ? lastMatchedAt : stoppedAt
                )
            )
        }
    }

    /// 把狀態檔的切換與退役寫進共用資料庫，寫好之後才刪除之前的版本寫回的序號；中斷或失敗時由下次啟動重做
    ///
    /// - Parameter checksum: 切換當時的資料集 checksum，補寫時不知道，為 `nil`
    func recordSwitchInLedger(checksum: String?) async {
        guard case .established(let state) = stateStore.access,
              let switchedAt = state.switchedAt else {
            return
        }

        let isRecorded = await ledger.recordSwitch(
            at: switchedAt,
            checksum: checksum,
            retirement: state.retirement,
            issue: await makeLagIssue(for: state)
        )
        guard isRecorded, state.retirement != nil else {
            return
        }
        updateStateFile { store throws(MigrationStateError) in
            try store.removeWriteBackRecord()
        }
    }
}

// MARK: - Private Method

private extension PrimarySwitchRecorder {

    /// 退役時 SwiftData 可能少了最後幾筆的問題紀錄
    ///
    /// 紀錄和退役在同一個交易寫入，共用資料庫已經有同一次停止寫回時不再記一次；在那之前判斷的依據都還在，重做得到同一個原因
    ///
    /// - Parameter state: 狀態檔的內容
    /// - Returns: 要一起寫入的問題，沒有少或已經記過時為 `nil`
    func makeLagIssue(for state: MigrationState) async -> MigrationIssue? {
        guard let retirement = state.retirement, retirement.isLegacyStoreBehind else {
            return nil
        }
        let status = await ledger.status()
        // 只有退役的時間不同，是退役之後又從空白開始或再匯入一次
        guard status?.retirement?.writeBackStoppedAt != retirement.writeBackStoppedAt
                || status?.retirement?.dataThrough != retirement.dataThrough else {
            return nil
        }

        // 切換的同時停止寫回而資料較舊，是由使用者選擇還原，兩邊沒有比對過
        let isRestored = retirement.writeBackStoppedAt == state.switchedAt
        let lag = isRestored ? LegacyStoreLag.notCompared : findLag(status: status) ?? .notCompared
        return MigrationIssue(.legacyStoreBehind, detail: lag.rawValue)
    }

    /// SwiftData 可能少了最後幾筆的原因
    ///
    /// - Parameter status: 共用資料庫的遷移狀態，讀不到時為 `nil`
    /// - Returns: 第一個成立的原因，確定有全部的寫入時為 `nil`
    func findLag(status: SharedLedgerStatus?) -> LegacyStoreLag? {
        LegacyStoreLag(
            sequences: stateStore.sequences,
            isLandingUnfinished: status?.unfinishedLanding != nil
        )
    }

    /// 更新狀態檔或序號檔，失敗時留下紀錄
    ///
    /// - Parameter update: 要做的更新
    func updateStateFile(
        _ update: (MigrationStateStore) throws(MigrationStateError) -> Void
    ) {
        do throws(MigrationStateError) {
            try update(stateStore)
        } catch {
            AppLogger.persistence.error("遷移狀態沒有更新：\(String(describing: error))")
        }
    }
}
