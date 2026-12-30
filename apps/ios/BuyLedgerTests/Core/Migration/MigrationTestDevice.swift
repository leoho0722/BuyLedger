//
//  MigrationTestDevice.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation
import SQLite3
import SwiftData
import Testing

@testable import BuyLedger

/// 模擬一支裝置：SwiftData 的資料庫與遷移檔案都在自己的暫存目錄，App 可以在上面重複啟動
struct MigrationTestDevice {

    // MARK: - Properties

    /// 啟動的時間，目錄名上是 `20261224T093015123Z`
    static let launchTime = Date(timeIntervalSince1970: 1_798_104_615.123)

    /// 每次啟動使用的 App 版本，也寫進狀態檔
    static let appVersion = "3.0.0 (1)"

    /// SwiftData 的資料庫
    let container: ModelContainer

    /// 遷移檔案的位置
    let locations: MigrationFileLocations

    /// 記下每件工作送出的摘要
    private let recordedSummaries = LockedValue<[MigrationSummary]>([])

    /// 每次啟動開啟 SwiftData 的次數
    private let recordedOpenings = LockedValue<[Int]>([])

    /// 放全部檔案的暫存目錄
    private let directory: TemporaryLedgerDirectory

    /// SwiftData 的資料庫檔案，資料只在記憶體時為 `nil`
    private let legacyStoreURL: URL?

    // MARK: - Init

    /// 建立裝置並寫入 SwiftData 的紀錄
    ///
    /// - Parameters:
    ///   - records: 要寫入 SwiftData 的紀錄
    ///   - isStoredInMemoryOnly: SwiftData 的資料是否只放在記憶體
    /// - Throws: 建立目錄、資料庫或寫入失敗時丟出錯誤
    init(inserting records: [any PersistentModel], isStoredInMemoryOnly: Bool = false) throws {
        directory = try TemporaryLedgerDirectory()
        locations = directory.locations
        let url = directory.locations.rootDirectory.appending(path: "BuyLedger.store")
        legacyStoreURL = isStoredInMemoryOnly ? nil : url
        container = try TestContainerCreationLock.withLock { () throws(PersistenceError) in
            isStoredInMemoryOnly
                ? PersistenceContainer.InMemory(context: .testing).makeContainer()
                : try PersistenceContainer(storeURL: url).makePersistentForTesting()
        }
        try insert(records)
    }

    /// 建立從來沒有 SwiftData 資料庫檔案的裝置，例如第一次安裝
    ///
    /// - Note: `container` 是空的記憶體資料庫，只在受測程式仍開啟 SwiftData 時使用
    /// - Throws: 建立目錄失敗時丟出錯誤
    init() throws {
        directory = try TemporaryLedgerDirectory()
        locations = directory.locations
        legacyStoreURL = directory.locations.rootDirectory.appending(path: "BuyLedger.store")
        container = TestContainerCreationLock.withLock {
            PersistenceContainer.InMemory(context: .testing).makeContainer()
        }
    }
}

// MARK: - Computed Properties

extension MigrationTestDevice {

    /// 隔天啟動的時間；目錄名上是 `20261225T093015123Z`
    static var nextDayTime: Date {
        launchTime.addingTimeInterval(86_400)
    }

    /// 切換的時間，在只匯入過的一小時後
    static var switchTime: Date {
        launchTime.addingTimeInterval(3_600)
    }

    /// 到目前為止每件工作送出的摘要
    var allSummaries: [MigrationSummary] {
        recordedSummaries.value
    }

    /// 到目前為止每次匯入送出的摘要
    var summaries: [MigrationImportSummary] {
        allSummaries.compactMap { summary in
            guard case .imported(let importSummary) = summary else {
                return nil
            }
            return importSummary
        }
    }

    /// 到目前為止每次切換送出的摘要
    var switchSummaries: [MigrationSwitchSummary] {
        allSummaries.compactMap { summary in
            guard case .switched(let switchSummary) = summary else {
                return nil
            }
            return switchSummary
        }
    }

    /// 到目前為止每次啟動開啟 SwiftData 的次數，依啟動的順序
    var legacyStoreOpenings: [Int] {
        recordedOpenings.value
    }

    /// 裝置上有沒有 SwiftData 的資料庫檔案
    var hasLegacyStoreFile: Bool {
        guard let legacyStoreURL else {
            return false
        }
        return FileManager.default.fileExists(atPath: legacyStoreURL.path)
    }

    /// 共用資料庫的檔案
    var sharedDatabaseURL: URL {
        locations.sharedDatabaseDirectory.appending(path: "BuyLedger-shared.db")
    }

    /// 目前寫在檔案裡的遷移狀態
    var stateAccess: MigrationStateStore.Access {
        MigrationStateStore(directory: locations.rootDirectory, writerBuild: "reader").access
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

    /// 建立不引用任何主檔的訂單，匯入時不會記錄問題
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - customerName: 客戶姓名
    ///   - currency: 幣別
    ///   - notes: 備註
    ///   - photos: 照片
    /// - Returns: 還沒寫入資料庫的訂單
    static func makeOrderRecord(
        id: String = "A0001",
        customerName: String = "Amy",
        currency: CurrencyCode = .twd,
        notes: String = "",
        photos: [Data] = []
    ) -> OrderRecord {
        OrderRecord(
            order: .fixture(
                id: id,
                customer: LedgerCustomer(name: customerName, initials: "AM", tier: .regular),
                currency: currency,
                orderSource: "",
                paymentMethod: "",
                notes: notes,
                photos: photos
            )
        )
    }

    /// 建立一次啟動使用的遷移組裝
    ///
    /// - Parameters:
    ///   - time: 啟動的時間，共用模組的時鐘也固定在這裡
    ///   - isLegacyStoreAvailable: SwiftData 的資料庫是否打得開
    ///   - availableCapacity: 裝置剩下的空間，`nil` 代表讀不到
    ///   - readAvailableCapacity: 取代 `availableCapacity`，讓同一次啟動途中的剩餘空間可以改變
    ///   - database: 取代 SwiftData 資料庫的物件，`nil` 時使用裝置上的資料庫
    /// - Returns: 遷移的組裝
    func makeAssembly(
        at time: Date = launchTime,
        isLegacyStoreAvailable: Bool = true,
        availableCapacity: Int64? = 1_000_000_000,
        readAvailableCapacity: (@Sendable () -> Int64?)? = nil,
        database: (any BuyLedgerDatabaseProtocol)? = nil
    ) -> MigrationAssembly {
        let identifiers = UUIDSequence()
        let openedDatabase = database ?? makeDatabase()
        let launchIndex = recordedOpenings.withValue { openings in
            openings.append(0)
            return openings.count - 1
        }
        return MigrationAssembly(
            environment: SharedLedgerTestSupport.makeEnvironment(
                in: directory,
                clockEpochMillis: EpochMilliseconds(time).value
            ),
            locations: locations,
            legacyStore: LegacyStore(debugFileURL: legacyStoreURL) { [recordedOpenings] in
                recordedOpenings.withValue {
                    $0[launchIndex] += 1
                }
                return LegacyStore.Opening(
                    database: openedDatabase,
                    isAvailable: isLegacyStoreAvailable
                )
            },
            appVersion: Self.appVersion,
            now: { time },
            makeUUID: { identifiers.next() },
            recordSummary: { [recordedSummaries] summary in
                recordedSummaries.withValue {
                    $0.append(summary)
                }
            },
            readAvailableCapacity: { _ in
                guard let readAvailableCapacity else {
                    return availableCapacity
                }
                return readAvailableCapacity()
            }
        )
    }

    /// 啟動 App，做完主內容出現之前的準備
    ///
    /// - Parameter assembly: 這次啟動的組裝
    /// - Returns: 準備完成的啟動
    func launch(_ assembly: MigrationAssembly) async -> MigrationTestLaunch {
        await MigrationTestLaunch(assembly.makeOperations())
    }

    /// 啟動 App，做完主內容出現之前的準備
    ///
    /// - Parameters:
    ///   - time: 啟動的時間，預設是切換的時間
    ///   - isLegacyStoreAvailable: SwiftData 的資料庫是否打得開
    ///   - availableCapacity: 裝置剩下的空間
    ///   - database: 取代 SwiftData 資料庫的物件，`nil` 時使用裝置上的資料庫
    /// - Returns: 準備完成的啟動
    func launch(
        at time: Date = switchTime,
        isLegacyStoreAvailable: Bool = true,
        availableCapacity: Int64 = 1_000_000_000,
        database: (any BuyLedgerDatabaseProtocol)? = nil
    ) async -> MigrationTestLaunch {
        await launch(
            makeAssembly(
                at: time,
                isLegacyStoreAvailable: isLegacyStoreAvailable,
                availableCapacity: availableCapacity,
                database: database
            )
        )
    }

    /// 隔天再次啟動 App，做完主內容出現之前的準備
    ///
    /// - Parameters:
    ///   - isLegacyStoreAvailable: SwiftData 的資料庫是否打得開
    ///   - availableCapacity: 裝置剩下的空間
    ///   - database: 取代 SwiftData 資料庫的物件，`nil` 時使用裝置上的資料庫
    /// - Returns: 準備完成的啟動
    func launchNextDay(
        isLegacyStoreAvailable: Bool = true,
        availableCapacity: Int64 = 1_000_000_000,
        database: (any BuyLedgerDatabaseProtocol)? = nil
    ) async -> MigrationTestLaunch {
        await launch(
            at: Self.nextDayTime,
            isLegacyStoreAvailable: isLegacyStoreAvailable,
            availableCapacity: availableCapacity,
            database: database
        )
    }

    /// 匯入完成而沒有切換就結束，留下的檔案和只匯入過的 2.7.0 相同
    ///
    /// - Parameter time: 匯入的時間
    /// - Throws: 匯入沒有完成時由 `#require` 丟出，關閉共用資料庫失敗時丟出錯誤
    func importLegacyStore(at time: Date = launchTime) async throws {
        let operations = makeAssembly(at: time).makeOperations()
        await operations.preparer.establishState(from: .missing)
        operations.launch.legacyStore.open()
        let attempt = await operations.importer.run()
        try #require(attempt == .ended(.completed))
        try await operations.ledger.environment.object.close()
    }

    /// 以裝置上的 SwiftData 建立正式程式使用的資料庫
    ///
    /// - Returns: 正式程式使用的資料庫
    func makeDatabase() -> BuyLedgerDatabase {
        BuyLedgerDatabase(modelContainer: container, resolveStoreDirectory: nil)
    }

    /// 刪除 SwiftData 的資料庫檔案，之後的啟動當成裝置上沒有它
    ///
    /// - Throws: 資料只在記憶體時由 `#require` 丟出，刪除失敗時丟出錯誤
    func removeLegacyStoreFiles() throws {
        let url = try #require(legacyStoreURL)
        for suffix in ["", "-wal", "-shm"] {
            let fileURL = URL(filePath: url.path + suffix)
            if FileManager.default.fileExists(atPath: fileURL.path) {
                try FileManager.default.removeItem(at: fileURL)
            }
        }
    }

    /// 把紀錄寫入 SwiftData
    ///
    /// - Parameter records: 要寫入的紀錄
    /// - Throws: 儲存失敗時丟出錯誤
    func insert(_ records: [any PersistentModel]) throws {
        let context = ModelContext(container)
        for record in records {
            context.insert(record)
        }
        try context.save()
    }

    /// 列出目錄裡的項目名稱
    ///
    /// - Parameter directory: 要列出的目錄
    /// - Returns: 依字母順序排列的名稱，不含隱藏項目；目錄不存在時是空的
    /// - Throws: 讀取目錄失敗時丟出錯誤
    func entryNames(in directory: URL) throws -> [String] {
        guard FileManager.default.fileExists(atPath: directory.path) else {
            return []
        }
        return try FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: .skipsHiddenFiles
        )
        .map(\.lastPathComponent)
        .sorted()
    }

    /// 列出移開保留的共用資料庫
    ///
    /// - Returns: 依字母順序排列的目錄名
    /// - Throws: 讀取目錄失敗時丟出錯誤
    func movedAsideDirectoryNames() throws -> [String] {
        try entryNames(in: locations.rootDirectory)
            .filter { $0.hasPrefix(locations.movedAsideDirectoryPrefix) }
    }

    /// 讓共用資料庫的檔案打不開
    ///
    /// - Throws: 建立目錄或寫檔失敗時丟出錯誤
    func damageSharedDatabase() throws {
        for suffix in ["-wal", "-shm"] {
            let sidecarURL = URL(filePath: sharedDatabaseURL.path + suffix)
            if FileManager.default.fileExists(atPath: sidecarURL.path) {
                try FileManager.default.removeItem(at: sidecarURL)
            }
        }
        try FileManager.default.createDirectory(
            at: locations.sharedDatabaseDirectory,
            withIntermediateDirectories: true
        )
        try Data(repeating: 0x5A, count: 8_192).write(to: sharedDatabaseURL)
    }

    /// 讓共用資料庫打得開，但讀不出遷移狀態
    ///
    /// - Throws: 開啟資料庫或寫入失敗時丟出錯誤
    func makeSharedStatusUnreadable() throws {
        try executeOnSharedDatabase(
            """
            INSERT OR REPLACE INTO MigrationMeta(key, value)
            VALUES ('importCompletedAt', 'unknown')
            """
        )
    }

    /// 不經受測程式，在共用資料庫執行一個指令
    ///
    /// - Parameter statement: SQL 指令
    /// - Throws: 開啟資料庫或執行失敗時丟出錯誤
    func executeOnSharedDatabase(_ statement: String) throws {
        _ = try SQLiteTestDatabase.firstColumnValues(
            of: statement,
            at: sharedDatabaseURL,
            flags: SQLITE_OPEN_READWRITE
        )
    }

    /// 讀過每張照片的內容後計算 SwiftData 的 checksum，訂單包含照片
    ///
    /// - Returns: checksum
    /// - Throws: 讀取失敗時丟出 `PersistenceError`
    func legacyChecksum() async throws -> String {
        try await makeDatabase().read { context throws(PersistenceError) -> String in
            var snapshot = try LegacyLedgerSnapshot(context: context)
            let records = try PersistenceError.mapFetch {
                try context.fetch(FetchDescriptor<OrderRecord>())
            }
            snapshot.orders = records.map { record in
                var order = LegacyOrder(record)
                order.photoHashes = record.photos.map(\.sha256)
                return order
            }
            return LedgerDatasetChecksum(snapshot: snapshot).report().checksum
        }
    }

    /// 讓共用資料庫記不下比對的結果，其他寫入照常；重複呼叫的結果相同
    ///
    /// - Throws: 開啟資料庫或寫入失敗時丟出錯誤
    func rejectComparisonRecords() throws {
        try executeOnSharedDatabase(
            """
            CREATE TRIGGER IF NOT EXISTS rejectComparison BEFORE INSERT ON MigrationMeta
            WHEN NEW.key = 'shadowLastCheckAt'
            BEGIN SELECT RAISE(ABORT, 'rejected'); END
            """
        )
    }

    /// 建立移開保留的共用資料庫目錄，內容是空的
    ///
    /// - Parameter count: 要建立幾份
    /// - Returns: 依字母順序排列的目錄名
    /// - Throws: 目錄建立失敗時丟出錯誤
    func makeMovedAsideDirectories(count: Int) throws -> [String] {
        let names = (1...count).map {
            "\(locations.movedAsideDirectoryPrefix)2026010\($0)T000000000Z"
        }
        for name in names {
            try FileManager.default.createDirectory(
                at: locations.rootDirectory.appending(path: name),
                withIntermediateDirectories: false
            )
        }
        return names
    }

    /// 刪除裝置上的全部檔案；先結束使用它們的啟動
    ///
    /// - Throws: 刪除失敗時丟出錯誤
    func remove() throws {
        try directory.remove()
    }

    /// 啟動一次切換到共用資料庫，改動共用資料庫的訂單後結束
    ///
    /// - Parameters:
    ///   - time: 切換的時間
    ///   - change: 在共用資料庫改動訂單的操作
    /// - Throws: 沒有切換時由 `#require` 丟出，改動或關閉共用資料庫失敗時丟出錯誤
    func switchToSharedLedger(
        at time: Date = switchTime,
        _ change: (SharedOrderTestAccess) async throws -> Void = { _ in }
    ) async throws {
        let launch = await launch(at: time)
        try #require(launch.status.mode == .sharedPrimary)
        try await change(launch.orders)
        try await launch.terminate()
    }

    /// 留下換回之前的版本、改回以 SwiftData 為主之後的紀錄；兩邊的資料由呼叫端先準備成相同
    ///
    /// - Parameter time: 改回以 SwiftData 為主的時間
    /// - Throws: 讀寫狀態檔或共用資料庫失敗時丟出錯誤
    func rollBackToLegacyStore(at time: Date = nextDayTime) throws {
        let landedAt = EpochMilliseconds(time).value
        try setStateFields([
            .primaryStore: "swiftData",
            .hasUnlandedSharedData: false,
            .landedAt: landedAt,
        ])
        try setSharedMeta("landedAt", to: String(landedAt))
    }

    /// 不經受測程式改寫狀態檔的欄位，其他欄位不變
    ///
    /// - Parameter fields: 新的值，`nil` 時刪除這個欄位
    /// - Throws: 讀寫狀態檔失敗時丟出錯誤
    func setStateFields(_ fields: [MigrationState.CodingKeys: Any?]) throws {
        let url = MigrationStateStoreTestSupport.stateFileURL(in: locations.rootDirectory)
        var object = try MigrationStateStoreTestSupport.readObject(at: url)
        for (key, value) in fields {
            object[key.stringValue] = value
        }
        try JSONSerialization.data(withJSONObject: object).write(to: url, options: .atomic)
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

    /// 列出再匯入已經退役的 SwiftData 之前，以及改回以 SwiftData 為主之前的冷備份
    ///
    /// - Returns: 依字母順序排列的目錄名
    /// - Throws: 讀取目錄失敗時丟出錯誤
    func landingBackupNames() throws -> [String] {
        try backupNames(withPrefix: "landing-")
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
            try PersistenceContainer(storeURL: copyURL.appending(path: "BuyLedger.store"))
                .makePersistentForTesting()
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

    /// 只改動共用資料庫的訂單，兩邊的資料變成不同
    ///
    /// - Throws: 開啟資料庫或寫入失敗時丟出錯誤
    func changeSharedOrders() throws {
        try executeOnSharedDatabase("UPDATE LedgerOrder SET notes = 'changed'")
    }

    /// 讓共用資料庫的訂單在每次匯入完成之後都被改動，重建也不會相同
    ///
    /// - Throws: 開啟資料庫或寫入失敗時丟出錯誤
    func changeSharedOrdersAfterEachImport() throws {
        try changeSharedOrders()
        try executeOnSharedDatabase(
            """
            CREATE TRIGGER changeOrders AFTER INSERT ON MigrationMeta
            WHEN NEW.key = 'importCompletedAt'
            BEGIN UPDATE LedgerOrder SET notes = 'changed'; END
            """
        )
    }

    /// 讓共用資料庫寫不進幣別快取，其他寫入照常
    ///
    /// - Throws: 開啟資料庫或寫入失敗時丟出錯誤
    func rejectSharedCurrencies() throws {
        try executeOnSharedDatabase(
            """
            CREATE TRIGGER rejectCurrencies BEFORE INSERT ON CurrencyMetadata
            BEGIN SELECT RAISE(ABORT, 'rejected'); END
            """
        )
    }

    /// 讓之前寫不進去的幣別快取恢復正常
    ///
    /// - Throws: 開啟資料庫或寫入失敗時丟出錯誤
    func acceptSharedCurrencies() throws {
        try executeOnSharedDatabase("DROP TRIGGER rejectCurrencies")
    }

    /// 讀出共用資料庫的幣別快取
    ///
    /// - Returns: 依字母順序排列的幣別代碼
    /// - Throws: 開啟資料庫或讀取失敗時丟出錯誤
    func sharedCurrencyCodes() throws -> [String] {
        try SQLiteTestDatabase.firstColumnValues(
            of: "SELECT code FROM CurrencyMetadata ORDER BY code",
            at: sharedDatabaseURL
        )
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
