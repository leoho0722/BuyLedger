//
//  MigrationTestDevice.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import ComposableArchitecture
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

    /// SwiftData 的資料庫
    private(set) var container: ModelContainer

    /// 遷移檔案的位置
    let locations: MigrationFileLocations

    /// 記下每件工作送出的摘要
    private let recordedSummaries = LockIsolated<[MigrationSummary]>([])

    /// 放全部檔案的暫存目錄
    private let directory: TemporaryLedgerDirectory

    /// SwiftData 的資料庫放在哪裡
    private let legacyStore: LegacyStoreSource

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
        legacyStore = isStoredInMemoryOnly ? .inMemory : .file(url)
        container = try TestContainerCreationLock.withLock { () throws(PersistenceError) in
            isStoredInMemoryOnly
                ? PersistenceContainer.makeInMemory(for: .testing)
                : try PersistenceContainer.makePersistentForTesting(storeURL: url)
        }
        try insert(records)
    }
}

// MARK: - Computed Properties

extension MigrationTestDevice {

    /// 落地的啟動時間，在匯入的隔天；目錄名上是 `20261225T093015123Z`
    static var landingTime: Date {
        launchTime.addingTimeInterval(86_400)
    }

    /// 啟動以共用資料庫為主的版本的時間，在匯入的一小時後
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

    /// 到目前為止每次比對送出的摘要
    var comparisonSummaries: [MigrationComparisonSummary] {
        allSummaries.compactMap { summary in
            guard case .compared(let comparisonSummary) = summary else {
                return nil
            }
            return comparisonSummary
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

    /// 到目前為止每次落地送出的摘要
    var landingSummaries: [MigrationLandingSummary] {
        allSummaries.compactMap { summary in
            guard case .landed(let landingSummary) = summary else {
                return nil
            }
            return landingSummary
        }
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

    /// 到目前為止切換後每次比對與對齊送出的摘要
    var alignmentSummaries: [MigrationAlignmentSummary] {
        allSummaries.compactMap { summary in
            guard case .aligned(let alignmentSummary) = summary else {
                return nil
            }
            return alignmentSummary
        }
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
    ///   - buildPrimaryStore: 這個版本要以哪一個資料庫為主
    ///   - isLegacyStoreAvailable: SwiftData 的資料庫是否正常開啟
    ///   - availableCapacity: 裝置剩下的空間，`nil` 代表讀不到
    ///   - readAvailableCapacity: 取代 `availableCapacity`，讓同一次啟動途中的剩餘空間可以改變
    ///   - calendar: 判斷是否同一天的曆法與時區
    ///   - monthlyFormulaProbe: 對照各月份合計的方式，預設和正式程式相同
    ///   - database: 取代 SwiftData 資料庫的物件，`nil` 時使用裝置上的資料庫
    ///   - requiresWriteBack: 是否和正式程式一樣，要先接上寫回掛勾才能寫入共用資料庫
    /// - Returns: 遷移的組裝
    func makeAssembly(
        at time: Date = launchTime,
        buildPrimaryStore: MigrationPrimaryStore = .swiftData,
        isLegacyStoreAvailable: Bool = true,
        availableCapacity: Int64? = 1_000_000_000,
        readAvailableCapacity: (@Sendable () -> Int64?)? = nil,
        calendar: Calendar = TestEnvironment.fixedCalendar(),
        monthlyFormulaProbe: MonthlyFormulaProbe = DashboardFormulaProbe(monthlyGoal: 0).probe,
        database: (any BuyLedgerDatabaseProtocol)? = nil,
        requiresWriteBack: Bool = false
    ) -> MigrationAssembly {
        let uuid = UUIDGenerator.incrementing
        return MigrationAssembly(
            buildPrimaryStore: buildPrimaryStore,
            environment: SharedLedgerTestSupport.makeEnvironment(
                in: directory,
                clockEpochMillis: EpochMilliseconds(time).value,
                requiresWriteBack: requiresWriteBack
            ),
            locations: locations,
            database: database ?? makeDatabase(),
            legacyStore: isLegacyStoreAvailable ? legacyStore : nil,
            appVersion: "2.7.0 (1)",
            calendar: calendar,
            now: { time },
            makeUUID: { uuid() },
            monthlyFormulaProbe: monthlyFormulaProbe,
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
            },
            writeBackPriority: .userInitiated
        )
    }

    /// 啟動 App，做完主內容出現之前的準備
    ///
    /// - Parameter assembly: 這次啟動的組裝
    /// - Returns: 準備完成的啟動
    func launch(_ assembly: MigrationAssembly) async -> MigrationTestLaunch {
        await MigrationTestLaunch(assembly.makeOperations())
    }

    /// 啟動以 SwiftData 為主的版本並完成匯入；之後的寫入只進到 SwiftData，下次啟動才重新匯入
    ///
    /// - Parameters:
    ///   - time: 啟動的時間
    ///   - database: 取代 SwiftData 資料庫的物件，`nil` 時使用裝置上的資料庫
    /// - Returns: 匯入完成、還沒比對過的啟動
    func launchAfterImport(
        at time: Date = launchTime,
        database: (any BuyLedgerDatabaseProtocol)? = nil
    ) async -> MigrationTestLaunch {
        let launch = await launch(makeAssembly(at: time, database: database))
        #expect(await launch.perform(.importLegacyStore) == .imported)
        #expect(launch.operations.coordinator.permission == .shadow)
        return launch
    }

    /// 以裝置上的 SwiftData 建立正式程式使用的資料庫
    ///
    /// - Returns: 正式程式使用的資料庫
    func makeDatabase() -> BuyLedgerDatabase {
        BuyLedgerDatabase(modelContainer: container, storeLocation: .inMemory)
    }

    /// 原本的檔案移走之後，在同一個位置重新開啟空白的 SwiftData 資料庫
    ///
    /// - Returns: 使用新資料庫的同一支裝置
    /// - Throws: 資料只在記憶體時由 `#require` 丟出，開啟失敗時丟出 `PersistenceError`
    func reopeningLegacyStore() throws -> Self {
        let url = try #require(legacyStoreURL)
        var device = self
        device.container = try TestContainerCreationLock.withLock {
            () throws(PersistenceError) in
            try PersistenceContainer.makePersistentForTesting(storeURL: url)
        }
        return device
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

    /// 讀過每張照片的內容後計算 SwiftData 的 checksum
    ///
    /// - Returns: checksum
    /// - Throws: 讀取失敗時丟出 `PersistenceError`
    func legacyChecksum() async throws -> String {
        try await AlignmentTestSupport.legacyChecksum(of: makeDatabase())
    }

    /// 讓共用資料庫記不下比對的結果，其他寫入照常
    ///
    /// - Throws: 開啟資料庫或寫入失敗時丟出錯誤
    func rejectComparisonRecords() throws {
        try executeOnSharedDatabase(
            """
            CREATE TRIGGER rejectComparison BEFORE INSERT ON MigrationMeta
            WHEN NEW.key = 'shadowCheckCount'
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

    /// 改寫共用資料庫每個商品的識別碼
    ///
    /// - Parameter id: 新的識別碼，不檢查格式；格式不對時 Swift 端讀不懂，共用模組照常讀寫
    /// - Throws: 開啟資料庫或寫入失敗時丟出錯誤
    func setSharedOrderItemID(to id: String) throws {
        try executeOnSharedDatabase("UPDATE OrderItem SET id = '\(id)'")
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

    /// 讓共用資料庫不能新增訂單，其他寫入照常
    ///
    /// - Throws: 開啟資料庫或寫入失敗時丟出錯誤
    func rejectSharedOrders() throws {
        try executeOnSharedDatabase(
            """
            CREATE TRIGGER rejectOrders BEFORE INSERT ON LedgerOrder
            BEGIN SELECT RAISE(ABORT, 'rejected'); END
            """
        )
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

    /// 放回刪除或毀損的照片檔
    ///
    /// - Parameter photo: 照片原本的內容
    /// - Throws: 寫入失敗時丟出錯誤
    func restoreSharedPhotoFile(of photo: Data) throws {
        try photo.write(to: locations.photosDirectory.appending(path: photo.sha256))
    }

    /// 換掉共用資料庫一張照片檔的內容，大小不變
    ///
    /// - Parameter photo: 照片原本的內容
    /// - Throws: 寫入失敗時丟出錯誤
    func damageSharedPhotoFile(of photo: Data) throws {
        try Data(repeating: 0xFF, count: photo.count).write(
            to: locations.photosDirectory.appending(path: photo.sha256)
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

    /// 啟動以共用資料庫為主的版本，做完主內容出現之前的準備
    ///
    /// - Parameters:
    ///   - time: 啟動的時間
    ///   - isLegacyStoreAvailable: SwiftData 的資料庫是否正常開啟
    ///   - availableCapacity: 裝置剩下的空間
    ///   - database: 取代 SwiftData 資料庫的物件，`nil` 時使用裝置上的資料庫
    /// - Returns: 準備完成的啟動
    func launchSharedBuild(
        at time: Date = switchTime,
        isLegacyStoreAvailable: Bool = true,
        availableCapacity: Int64 = 1_000_000_000,
        database: (any BuyLedgerDatabaseProtocol)? = nil
    ) async -> MigrationTestLaunch {
        await launch(
            makeAssembly(
                at: time,
                buildPrimaryStore: .shared,
                isLegacyStoreAvailable: isLegacyStoreAvailable,
                availableCapacity: availableCapacity,
                database: database
            )
        )
    }

    /// 隔天再次啟動以共用資料庫為主的版本，這時今天還沒比對過
    ///
    /// - Parameters:
    ///   - isLegacyStoreAvailable: SwiftData 的資料庫是否正常開啟
    ///   - availableCapacity: 裝置剩下的空間
    ///   - database: 取代 SwiftData 資料庫的物件，`nil` 時使用裝置上的資料庫
    /// - Returns: 準備完成的啟動
    func launchSharedBuildNextDay(
        isLegacyStoreAvailable: Bool = true,
        availableCapacity: Int64 = 1_000_000_000,
        database: (any BuyLedgerDatabaseProtocol)? = nil
    ) async -> MigrationTestLaunch {
        await launchSharedBuild(
            at: Self.landingTime,
            isLegacyStoreAvailable: isLegacyStoreAvailable,
            availableCapacity: availableCapacity,
            database: database
        )
    }

    /// 切換後改動訂單，並在寫回 SwiftData 之前終止
    ///
    /// - Parameter change: 改動訂單的操作，都不會寫回
    /// - Throws: 改動或關閉共用資料庫失敗時丟出錯誤
    func terminateBeforeWriteBack(
        _ change: (OrderService) async throws -> Void
    ) async throws {
        let launch = await launchSharedBuild()
        // 停在快照時，之後的寫入都不會寫回
        _ = await launch.operations.coordinator.takeSnapshot {}
        try await change(launch.makeOrderService(for: makeDatabase()))
        try await launch.terminate()
    }

    /// 直接換掉 SwiftData 一筆訂單的照片，不改變共用資料庫
    ///
    /// - Parameters:
    ///   - orderID: 訂單編號
    ///   - photos: 新的照片
    /// - Throws: 找不到訂單，或讀取、儲存失敗時丟出錯誤
    func replaceLegacyPhotos(ofOrder orderID: String, with photos: [Data]) throws {
        let context = ModelContext(container)
        let records = try context.fetch(FetchDescriptor<OrderRecord>())
        try #require(records.first { $0.id == orderID }).photos = photos
        try context.save()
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

    /// SwiftData 的資料庫檔案，資料只在記憶體時為 `nil`
    var legacyStoreURL: URL? {
        guard case .file(let url) = legacyStore else {
            return nil
        }
        return url
    }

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
