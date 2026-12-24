//
//  MigrationTestDevice+Landing.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation
import SwiftData

@testable import BuyLedger

// MARK: - Computed Properties

extension MigrationTestDevice {

    /// 落地的啟動時間，在匯入的隔天；目錄名上是 `20261225T093015123Z`
    static var landingTime: Date {
        launchTime.addingTimeInterval(86_400)
    }

    /// 狀態檔的原始內容，沒有檔案時為 `nil`
    var stateFileData: Data? {
        let url = MigrationStateStoreTestSupport.stateFileURL(in: locations.rootDirectory)
        return try? Data(contentsOf: url)  // 失敗代表沒有檔案
    }

    /// 狀態檔的內容，沒有可用的狀態檔時為 `nil`
    var state: MigrationState? {
        guard case .established(let state) = stateAccess else {
            return nil
        }
        return state
    }
}

// MARK: - Internal Method

extension MigrationTestDevice {

    /// 匯入後由較新的版本改用共用資料庫為主，並在共用資料庫改動訂單
    ///
    /// - Parameters:
    ///   - time: 改用共用資料庫為主的時間，預設在匯入的一小時後
    ///   - change: 在共用資料庫改動訂單的操作
    /// - Throws: 匯入、改動或寫檔失敗時丟出錯誤
    func switchToSharedStore(
        at time: Date = launchTime.addingTimeInterval(3_600),
        _ change: (OrderService) async throws -> Void = { _ in }
    ) async throws {
        let launch = await launchAfterImport()
        let environment = launch.operations.ledger.environment
        try await change(
            SharedOrderAdapter(environment: environment, makeUUID: { UUID() }).service
        )
        try launch.operations.stateStore.recordSwitch(at: EpochMilliseconds(time))
        try await launch.terminate()
        try setSharedMeta("primarySwitchedAt", to: "\(EpochMilliseconds(time).value)")
    }

    /// 改寫共用資料庫的一個遷移欄位
    ///
    /// - Parameters:
    ///   - key: 欄位的鍵
    ///   - value: 新的值，`nil` 時刪除這個欄位
    /// - Throws: 開啟資料庫或寫入失敗時丟出錯誤
    func setSharedMeta(_ key: String, to value: String?) throws {
        try executeOnSharedDatabase(
            value.map {
                "INSERT OR REPLACE INTO MigrationMeta(key, value) VALUES ('\(key)', '\($0)')"
            } ?? "DELETE FROM MigrationMeta WHERE key = '\(key)'"
        )
    }

    /// 讀出共用資料庫的一個遷移欄位
    ///
    /// - Parameter key: 欄位的鍵
    /// - Returns: 欄位的值，沒有時為 `nil`
    /// - Throws: 開啟資料庫或讀取失敗時丟出錯誤
    func sharedMeta(_ key: String) throws -> String? {
        try SQLiteTestDatabase.firstColumnValues(
            of: "SELECT value FROM MigrationMeta WHERE key = '\(key)'",
            at: sharedDatabaseURL
        ).first
    }

    /// 讓共用資料庫寫不進指定的遷移欄位，其他寫入照常
    ///
    /// - Parameter key: 欄位的鍵
    /// - Throws: 開啟資料庫或寫入失敗時丟出錯誤
    func rejectSharedMeta(_ key: String) throws {
        try executeOnSharedDatabase(
            """
            CREATE TRIGGER reject_\(key) BEFORE INSERT ON MigrationMeta
            WHEN NEW.key = '\(key)'
            BEGIN SELECT RAISE(ABORT, 'rejected'); END
            """
        )
    }

    /// 讓之前寫不進去的遷移欄位恢復正常
    ///
    /// - Parameter key: 欄位的鍵
    /// - Throws: 開啟資料庫或寫入失敗時丟出錯誤
    func acceptSharedMeta(_ key: String) throws {
        try executeOnSharedDatabase("DROP TRIGGER reject_\(key)")
    }

    /// 刪除 SwiftData 裡一種紀錄的全部內容
    ///
    /// - Parameter type: 要刪除的紀錄
    /// - Throws: 讀取或儲存失敗時丟出錯誤
    func removeLegacyRecords<Record: PersistentModel>(of type: Record.Type) throws {
        let context = ModelContext(container)
        for record in try context.fetch(FetchDescriptor<Record>()) {
            context.delete(record)
        }
        try context.save()
    }

    /// 列出落地之前的冷備份
    ///
    /// - Returns: 依字母順序排列的目錄名
    /// - Throws: 讀取目錄失敗時丟出錯誤
    func landingBackupNames() throws -> [String] {
        try backupNames(withPrefix: "landing-")
    }

    /// 列出對齊之前的冷備份
    ///
    /// - Returns: 依字母順序排列的目錄名
    /// - Throws: 讀取目錄失敗時丟出錯誤
    func alignmentBackupNames() throws -> [String] {
        try backupNames(withPrefix: "alignment-")
    }

    /// 列出名稱是指定開頭的冷備份
    ///
    /// - Parameter prefix: 目錄名的開頭
    /// - Returns: 依字母順序排列的目錄名
    /// - Throws: 讀取目錄失敗時丟出錯誤
    func backupNames(withPrefix prefix: String) throws -> [String] {
        try entryNames(in: locations.backupsDirectory).filter { $0.hasPrefix(prefix) }
    }

    /// 讀出 SwiftData 的訂單與照片
    ///
    /// - Returns: 依訂單編號對照的照片內容，照片依顯示順序
    /// - Throws: 讀取失敗時丟出錯誤
    func legacyPhotos() throws -> [String: [Data]] {
        try photos(in: container)
    }

    /// 讀出一份冷備份的訂單與照片；開啟的是複本，備份本身不會改變
    ///
    /// - Parameter name: 冷備份的目錄名
    /// - Returns: 依訂單編號對照的照片內容，照片依顯示順序
    /// - Throws: 複製、開啟或讀取失敗時丟出錯誤
    func backupPhotos(named name: String) throws -> [String: [Data]] {
        let copyURL = URL.temporaryDirectory.appending(path: "Backup-\(UUID().uuidString)")
        try FileManager.default.copyItem(
            at: locations.backupsDirectory.appending(path: name),
            to: copyURL
        )
        defer {
            MigrationStateStoreTestSupport.removeDirectory(copyURL)
        }
        let backup = try TestContainerCreationLock.withLock { () throws(PersistenceError) in
            try PersistenceContainer.makePersistentForTesting(
                storeURL: copyURL.appending(path: "BuyLedger.store")
            )
        }
        return try photos(in: backup)
    }

    /// 共用資料庫是否有這張照片的檔案
    ///
    /// - Parameter photo: 照片的內容
    /// - Returns: 檔案是否存在
    func hasSharedPhotoFile(of photo: Data) -> Bool {
        FileManager.default.fileExists(
            atPath: locations.photosDirectory.appending(path: photo.sha256).path
        )
    }

    /// 刪除共用資料庫的一張照片檔，紀錄仍然引用它
    ///
    /// - Parameter photo: 照片的內容
    /// - Throws: 刪除失敗時丟出錯誤
    func removeSharedPhotoFile(of photo: Data) throws {
        try FileManager.default.removeItem(
            at: locations.photosDirectory.appending(path: photo.sha256)
        )
    }

    /// 列出目錄下每一個檔案與目錄，用來確認沒有寫入任何檔案
    ///
    /// - Returns: 依字母順序排列的相對路徑；SQLite 的附屬檔與序號檔每次開啟都可能改變，不包含在內
    /// - Throws: 讀取目錄失敗時丟出錯誤
    func filePaths() throws -> [String] {
        try FileManager.default.subpathsOfDirectory(atPath: locations.rootDirectory.path)
            .filter { path in
                !path.hasSuffix("-wal") && !path.hasSuffix("-shm")
                    && !path.hasSuffix("BuyLedger-migration-sequence.json")
            }
            .sorted()
    }
}

// MARK: - Private Method

private extension MigrationTestDevice {

    /// 讀出一個 SwiftData 資料庫的訂單與照片
    ///
    /// - Parameter container: 要讀取的資料庫
    /// - Returns: 依訂單編號對照的照片內容，照片依顯示順序
    /// - Throws: 讀取失敗時丟出錯誤
    func photos(in container: ModelContainer) throws -> [String: [Data]] {
        let records = try ModelContext(container).fetch(FetchDescriptor<OrderRecord>())
        return Dictionary(uniqueKeysWithValues: records.map { ($0.id, $0.photos) })
    }
}
