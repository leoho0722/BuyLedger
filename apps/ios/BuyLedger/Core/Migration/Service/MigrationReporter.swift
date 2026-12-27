//
//  MigrationReporter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import OSLog

/// 讀出遷移狀態頁要顯示的內容
struct MigrationReporter: Sendable {

    // MARK: - Properties

    /// 切換之前使用的 SwiftData；這次啟動沒有開啟時不為了計算筆數而開啟
    let legacyStore: LegacyStore

    /// 計算 SwiftData 的筆數
    let legacyReader: LegacyLedgerReader

    /// 開啟共用資料庫的方式，也由它取得狀態檔與檔案的位置
    let preparer: LedgerPreparer
}

// MARK: - Internal Method

extension MigrationReporter {

    /// 讀出兩個資料庫的筆數、遷移紀錄與移開保留的共用資料庫，不會建立共用資料庫
    ///
    /// - Returns: 狀態頁顯示的內容
    func makeReport() async -> MigrationReport {
        MigrationReport(
            legacyRecordCounts: await legacyRecordCounts(),
            ledger: await preparer.currentAccess(),
            switchedAt: switchedAt,
            retirement: preparer.validRetirement,
            movedAsideLedgers: movedAsideLedgers()
        )
    }
}

// MARK: - Private Method

private extension MigrationReporter {

    /// 狀態檔記錄的切換時間，不是以共用資料庫為主時為 `nil`
    var switchedAt: EpochMilliseconds? {
        guard case .established(let state) = preparer.stateStore.access,
              state.primaryStore == .shared else {
            return nil
        }
        return state.switchedAt
    }

    /// 計算 SwiftData 每一種紀錄的筆數，不讀出內容
    ///
    /// - Returns: 每一種紀錄的筆數，資料庫沒有開啟或讀取失敗時為 `nil`
    func legacyRecordCounts() async -> [DatasetEntity: Int]? {
        guard legacyStore.access == .opened else {
            return nil
        }
        do {
            return try await legacyReader.countRecords()
        } catch {
            AppLogger.persistence.error("讀不到 SwiftData 的筆數：\(String(describing: error))")
            return nil
        }
    }

    /// 列出移開保留的共用資料庫，看不出時間的放在最後
    ///
    /// - Returns: 越晚移開的越前面，讀不到目錄時為 `nil`
    func movedAsideLedgers() -> [MovedAsideLedger]? {
        let locations = preparer.locations
        return locations.movedAsideDirectoryNames()?
            .map {
                MovedAsideLedger(directoryName: $0, prefix: locations.movedAsideDirectoryPrefix)
            }
            .sorted { first, second in
                guard let firstTime = first.movedAt, let secondTime = second.movedAt else {
                    return first.movedAt != nil && second.movedAt == nil
                }
                return firstTime > secondTime
            }
    }
}
