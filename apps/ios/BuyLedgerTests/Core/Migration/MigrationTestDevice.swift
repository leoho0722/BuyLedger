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

    /// SwiftData 的資料庫檔案，資料只在記憶體時為 `nil`
    private var legacyStoreURL: URL? {
        guard case .file(let url) = legacyStore else {
            return nil
        }
        return url
    }

    /// 目前寫在檔案裡的遷移狀態
    var stateAccess: MigrationStateStore.Access {
        MigrationStateStore(directory: locations.rootDirectory, writerBuild: "reader").access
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
    ///   - calendar: 判斷是否同一天的曆法與時區
    ///   - monthlyFormulaProbe: 對照各月份合計的方式，預設和正式程式相同
    ///   - database: 取代 SwiftData 資料庫的物件，`nil` 時使用裝置上的資料庫
    /// - Returns: 遷移的組裝
    func makeAssembly(
        at time: Date = launchTime,
        buildPrimaryStore: MigrationPrimaryStore = .swiftData,
        isLegacyStoreAvailable: Bool = true,
        availableCapacity: Int64? = 1_000_000_000,
        calendar: Calendar = TestEnvironment.fixedCalendar(),
        monthlyFormulaProbe: MonthlyFormulaProbe = DashboardFormulaProbe(monthlyGoal: 0).probe,
        database: (any BuyLedgerDatabaseProtocol)? = nil
    ) -> MigrationAssembly {
        let uuid = UUIDGenerator.incrementing
        return MigrationAssembly(
            buildPrimaryStore: buildPrimaryStore,
            environment: makeSharedEnvironment(
                configuration: directory.configuration(
                    clockEpochMillis: EpochMilliseconds(time).value
                )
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
            readAvailableCapacity: { _ in availableCapacity }
        )
    }

    /// 啟動 App，做完主內容出現之前的準備
    ///
    /// - Parameter assembly: 這次啟動的組裝
    /// - Returns: 準備完成的啟動
    func launch(_ assembly: MigrationAssembly) async -> MigrationTestLaunch {
        await MigrationTestLaunch(assembly.makeOperations())
    }

    /// 啟動 App 並完成匯入，之後的寫入都會在共用資料庫重做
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
}
