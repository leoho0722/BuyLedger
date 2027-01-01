//
//  MigrationColdBackupTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import SQLite3
import SwiftData
import Testing

@testable import BuyLedger

/// `MigrationColdBackup` 的單元測試
final class MigrationColdBackupTests {

    // MARK: - Properties

    /// 第一次備份的時間，目錄名上是 `20231114T221320125Z`
    private let firstDate = Date(timeIntervalSince1970: 1_700_000_000.125)

    /// 第一筆訂單的照片內容
    private let photos = [Data([0xFF, 0xD8, 0x01]), Data([0xFF, 0xD8, 0x02, 0x03])]

    /// 這個測試自己的暫存目錄
    private let workspace = FileManager.default.temporaryDirectory.appending(
        path: "MigrationColdBackupTests-\(UUID().uuidString)",
        directoryHint: .isDirectory
    )

    // MARK: - Init

    /// 刪除測試用過的暫存目錄
    deinit {
        try? FileManager.default.removeItem(at: workspace)  // 失敗可忽略，因為目錄名稱含 UUID
    }

    // spectra-scenario: legacy-store-import / Writing the original cold backup
    /// 驗證第一次備份寫出 `original-<UTC>` 目錄，內容完整且沒有排除在裝置備份之外
    ///
    /// - Throws: 建立測試資料、備份或讀取備份失敗時丟出錯誤
    @Test
    func prepareOriginal_第一次備份_寫出完整且納入裝置備份的原始備份() throws {
        // Given
        let container = try makeStore()
        let coldBackup = makeColdBackup()

        // When
        let backup = try coldBackup.prepareOriginal()

        // Then
        #expect(backup.lastPathComponent == "original-20231114T221320125Z")
        let database = SQLiteTestDatabase(url: backup.appending(path: "BuyLedger.store"))
        let integrityResults = try database.firstColumnValues(of: "PRAGMA integrity_check")
        #expect(integrityResults == ["ok"])
        let values = try backup.resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(values.isExcludedFromBackup == false)
        withExtendedLifetime(container) {}
    }

    /// 驗證來源使用 WAL 時，備份仍是單一檔案
    ///
    /// - Throws: 建立測試資料、備份或讀取目錄失敗時丟出錯誤
    @Test
    func prepareOriginal_來源使用WAL_備份目錄只有資料庫檔案() throws {
        // Given
        let container = try makeStore()
        let coldBackup = makeColdBackup()

        // When
        let backup = try coldBackup.prepareOriginal()

        // Then
        #expect(try contentNames(of: backup) == ["BuyLedger.store"])
        withExtendedLifetime(container) {}
    }

    /// 驗證已經有原始備份時直接回傳它，不重寫內容
    ///
    /// - Throws: 建立測試資料、備份或讀取備份失敗時丟出錯誤
    @Test
    func prepareOriginal_已有原始備份_回傳同一份且內容不變() throws {
        // Given
        let container = try makeStore()
        let original = try makeColdBackup().prepareOriginal()
        let originalBytes = try Data(contentsOf: original.appending(path: "BuyLedger.store"))
        try insertOrder(id: "A0003", photos: [], into: container)
        let coldBackup = makeColdBackup(after: 60)

        // When
        let backup = try coldBackup.prepareOriginal()

        // Then
        #expect(backup.lastPathComponent == "original-20231114T221320125Z")
        #expect(try Data(contentsOf: backup.appending(path: "BuyLedger.store")) == originalBytes)
        #expect(try contentNames(of: backupsDirectory()) == ["original-20231114T221320125Z"])
    }

    /// 驗證還留在 `-wal`、沒併回主檔的資料也在備份裡
    ///
    /// - Throws: 建立測試資料、備份或開啟備份失敗時丟出錯誤
    @Test
    func prepareOriginal_最近的寫入還在WAL_備份含最近的寫入() throws {
        // Given
        let container = try makeStore()
        // 另一條連線停在讀取交易，之後的寫入併不回主檔，只會留在 -wal
        let reader = try beginReadTransaction()
        defer { sqlite3_close_v2(reader) }
        try insertOrder(id: "A0003", photos: [], into: container)
        let logPath = storeURL().path(percentEncoded: false) + "-wal"
        let attributes = try FileManager.default.attributesOfItem(atPath: logPath)
        try #require((attributes[.size] as? Int ?? 0) > 0)
        let coldBackup = makeColdBackup()

        // When
        let backup = try coldBackup.prepareOriginal()

        // Then
        let restored = try makeRestoredContainer(from: backup)
        #expect(try photosByOrderID(in: restored).keys.sorted() == ["A0001", "A0002", "A0003"])
        withExtendedLifetime(container) {}
    }

    // spectra-scenario: legacy-store-import / The cold backup opens with the legacy schema
    /// 驗證以目前的結構開啟備份，每種紀錄的筆數都與原始資料庫相同
    ///
    /// - Throws: 建立測試資料、備份或開啟備份失敗時丟出錯誤
    @Test
    func prepareOriginal_以目前的結構開啟備份_每種紀錄筆數與原始相同() throws {
        // Given
        let container = try makeStore()
        let coldBackup = makeColdBackup()

        // When
        let backup = try coldBackup.prepareOriginal()

        // Then
        let restored = try makeRestoredContainer(from: backup)
        let expectedCounts = [
            "訂單": 2,
            "開團": 1,
            "開團提醒": 1,
            "商品類別": 2,
            "付款方式": 1,
            "訂單來源": 1,
            "對帳狀態": 1,
            "費用項目": 1,
            "幣別資料": 1,
        ]
        #expect(try recordCounts(in: restored) == expectedCounts)
        #expect(try recordCounts(in: container) == expectedCounts)
    }

    // spectra-scenario: legacy-store-import / The cold backup opens with the legacy schema
    /// 驗證備份裡的照片位元組與寫入的相同
    ///
    /// - Throws: 建立測試資料、備份或開啟備份失敗時丟出錯誤
    @Test
    func prepareOriginal_訂單帶照片_備份裡的照片位元組相同() throws {
        // Given
        let container = try makeStore()
        let coldBackup = makeColdBackup()

        // When
        let backup = try coldBackup.prepareOriginal()

        // Then
        let restored = try makeRestoredContainer(from: backup)
        #expect(try photosByOrderID(in: restored) == ["A0001": photos, "A0002": []])
        withExtendedLifetime(container) {}
    }

    // spectra-scenario: legacy-store-import / Later backups do not replace the original
    /// 驗證寫第三份落地備份後，原始備份原封不動，其他備份只剩最新兩份
    ///
    /// - Throws: 建立測試資料、備份或讀取備份失敗時丟出錯誤
    @Test
    func prepareBackup_寫了三次落地備份_保留原始備份與最新兩份() throws {
        // Given
        let container = try makeStore()
        let original = try makeColdBackup().prepareOriginal()
        let originalBytes = try Data(contentsOf: original.appending(path: "BuyLedger.store"))
        try writeLandingBackup(with: makeColdBackup(after: 60))
        try writeLandingBackup(with: makeColdBackup(after: 120))
        let coldBackup = makeColdBackup(after: 180)

        // When
        try writeLandingBackup(with: coldBackup)

        // Then
        let expectedNames = [
            "landing-20231114T221520125Z",
            "landing-20231114T221620125Z",
            "original-20231114T221320125Z",
        ]
        #expect(try contentNames(of: backupsDirectory()) == expectedNames)
        #expect(try Data(contentsOf: original.appending(path: "BuyLedger.store")) == originalBytes)
        withExtendedLifetime(container) {}
    }

    /// 驗證對齊與落地的備份合計只留最新兩份，原始備份不動
    ///
    /// - Throws: 建立測試資料、備份或讀取備份失敗時丟出錯誤
    @Test
    func prepareBackup_落地與對齊的備份交錯_合計保留最新兩份() throws {
        // Given
        let container = try makeStore()
        _ = try makeColdBackup().prepareOriginal()
        try writeBackup(for: .retiredStoreImport, with: makeColdBackup(after: 60))
        try writeBackup(for: .alignment, with: makeColdBackup(after: 120))
        let coldBackup = makeColdBackup(after: 180)

        // When
        try writeBackup(for: .retiredStoreImport, with: coldBackup)

        // Then
        let expectedNames = [
            "alignment-20231114T221520125Z",
            "landing-20231114T221620125Z",
            "original-20231114T221320125Z",
        ]
        #expect(try contentNames(of: backupsDirectory()) == expectedNames)
        withExtendedLifetime(container) {}
    }

    /// 驗證裝置時間倒退時，剛寫好的備份仍然保留
    ///
    /// - Throws: 建立測試資料、備份或讀取目錄失敗時丟出錯誤
    @Test
    func prepareBackup_裝置時間倒退_保留剛寫好的備份() throws {
        // Given
        let container = try makeStore()
        try writeLandingBackup(with: makeColdBackup(after: 120))
        try writeLandingBackup(with: makeColdBackup(after: 180))
        let coldBackup = makeColdBackup(after: 60)

        // When
        let backup = try writeLandingBackup(with: coldBackup)

        // Then
        let expectedNames = ["landing-20231114T221420125Z", "landing-20231114T221620125Z"]
        #expect(backup.lastPathComponent == "landing-20231114T221420125Z")
        #expect(try contentNames(of: backupsDirectory()) == expectedNames)
        withExtendedLifetime(container) {}
    }

    /// 驗證名稱認不得的目錄不會被當成舊備份刪掉
    ///
    /// - Throws: 建立測試資料、備份或讀取目錄失敗時丟出錯誤
    @Test
    func prepareBackup_資料夾裡有認不得的目錄_不刪除() throws {
        // Given
        let container = try makeStore()
        for name in ["landing-latest", "manual-copy"] {
            try FileManager.default.createDirectory(
                at: backupsDirectory().appending(path: name),
                withIntermediateDirectories: true
            )
        }
        try writeLandingBackup(with: makeColdBackup())
        try writeLandingBackup(with: makeColdBackup(after: 60))
        let coldBackup = makeColdBackup(after: 120)

        // When
        try writeLandingBackup(with: coldBackup)

        // Then
        let expectedNames = [
            "landing-20231114T221420125Z",
            "landing-20231114T221520125Z",
            "landing-latest",
            "manual-copy",
        ]
        #expect(try contentNames(of: backupsDirectory()) == expectedNames)
        withExtendedLifetime(container) {}
    }

    /// 驗證同名的備份已經寫好時不重寫，也不留暫存目錄
    ///
    /// - Throws: 建立測試資料、第一次備份或讀取備份失敗時丟出錯誤
    @Test
    func prepareBackup_同名的備份已寫好_沿用原本的備份() throws {
        // Given
        let container = try makeStore()
        let coldBackup = makeColdBackup()
        let existing = try writeLandingBackup(with: coldBackup)
        let existingBytes = try Data(contentsOf: existing.appending(path: "BuyLedger.store"))
        try insertOrder(id: "A0003", photos: [], into: container)
        #expect(coldBackup.hasBackup(named: existing.lastPathComponent))

        // When
        try writeLandingBackup(with: coldBackup)

        // Then
        #expect(try contentNames(of: backupsDirectory()) == ["landing-20231114T221320125Z"])
        #expect(try Data(contentsOf: existing.appending(path: "BuyLedger.store")) == existingBytes)
    }

    // spectra-scenario: legacy-store-import / The backup fails verification
    /// 驗證完整性檢查沒通過時丟出錯誤，不留下正式目錄與暫存目錄
    ///
    /// - Throws: 建立測試資料或讀取目錄失敗時丟出錯誤，未取得備份錯誤時由 `#require` 丟出
    @Test
    func prepareOriginal_備份驗證失敗_丟出驗證錯誤且不留下任何目錄() throws {
        // Given
        let container = try makeStore()
        let date = firstDate
        let coldBackup = MigrationColdBackup(storeURL: storeURL(), directory: backupsDirectory()) {
            date
        } checkIntegrity: { _ in
            false
        }
        var actualError: MigrationBackupError?

        // When
        do throws(MigrationBackupError) {
            _ = try coldBackup.prepareOriginal()
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        guard case .integrityCheckFailed = error else {
            Issue.record("預期驗證失敗，實際是 \(error)")
            return
        }
        #expect(try contentNames(of: backupsDirectory()).isEmpty)
        withExtendedLifetime(container) {}
    }

    // spectra-scenario: legacy-store-import / The backup is interrupted
    /// 驗證清理會刪掉中斷留下的暫存目錄，已經完成的原始備份不動
    ///
    /// - Throws: 建立測試資料、備份、清理或讀取目錄失敗時丟出錯誤
    @Test
    func removeUnfinishedBackups_有中斷留下的暫存目錄_只刪暫存目錄() throws {
        // Given
        let container = try makeStore()
        let coldBackup = makeColdBackup()
        _ = try coldBackup.prepareOriginal()
        try writeUnfinishedBackup()

        // When
        try coldBackup.removeUnfinishedBackups()

        // Then
        #expect(try contentNames(of: backupsDirectory()) == ["original-20231114T221320125Z"])
        withExtendedLifetime(container) {}
    }

    // spectra-scenario: legacy-store-import / The backup is interrupted
    /// 驗證中斷留下的暫存目錄不會被當成原始備份，會另寫一份完整的
    ///
    /// - Throws: 建立測試資料、備份或讀取備份失敗時丟出錯誤
    @Test
    func prepareOriginal_只有中斷留下的暫存目錄_另寫一份原始備份() throws {
        // Given
        let container = try makeStore()
        try writeUnfinishedBackup()
        let coldBackup = makeColdBackup()

        // When
        let backup = try coldBackup.prepareOriginal()

        // Then
        #expect(backup.lastPathComponent == "original-20231114T221320125Z")
        let database = SQLiteTestDatabase(url: backup.appending(path: "BuyLedger.store"))
        let integrityResults = try database.firstColumnValues(of: "PRAGMA integrity_check")
        #expect(integrityResults == ["ok"])
        withExtendedLifetime(container) {}
    }

    /// 驗證備份資料夾還不存在時清理不做事，也不建立資料夾
    ///
    /// - Throws: 清理失敗時丟出 `MigrationBackupError`
    @Test
    func removeUnfinishedBackups_備份資料夾不存在_不建立資料夾() throws {
        // Given
        let coldBackup = makeColdBackup()

        // When
        try coldBackup.removeUnfinishedBackups()

        // Then
        let path = backupsDirectory().path(percentEncoded: false)
        #expect(!FileManager.default.fileExists(atPath: path))
    }

    /// 驗證來源檔案不存在時回報開啟失敗，不會建立空的來源檔案
    ///
    /// - Throws: 讀取目錄失敗時丟出檔案錯誤，未取得備份錯誤時由 `#require` 丟出
    @Test
    func prepareOriginal_來源檔案不存在_丟出開啟錯誤且不建立來源檔案() throws {
        // Given
        let coldBackup = makeColdBackup()
        var actualError: MigrationBackupError?

        // When
        do throws(MigrationBackupError) {
            _ = try coldBackup.prepareOriginal()
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        guard case .databaseOpenFailed = error else {
            Issue.record("預期開啟失敗，實際是 \(error)")
            return
        }
        #expect(!FileManager.default.fileExists(atPath: storeURL().path(percentEncoded: false)))
        #expect(try contentNames(of: backupsDirectory()).isEmpty)
    }

    /// 驗證備份完成後，原本的資料庫仍可寫入與讀取
    ///
    /// - Throws: 建立測試資料、備份、寫入或讀取失敗時丟出錯誤
    @Test
    func prepareOriginal_備份完成後_來源資料庫仍可寫入與讀取() throws {
        // Given
        let container = try makeStore()
        let coldBackup = makeColdBackup()

        // When
        _ = try coldBackup.prepareOriginal()

        // Then
        try insertOrder(id: "A0003", photos: [], into: container)
        #expect(try photosByOrderID(in: container).keys.sorted() == ["A0001", "A0002", "A0003"])
    }
}

// MARK: - Private Method

private extension MigrationColdBackupTests {

    /// 在暫存目錄建立資料庫，每種紀錄至少寫入一筆
    ///
    /// - Returns: 開著中的資料庫容器
    /// - Throws: 目錄、容器或資料建立失敗時丟出錯誤
    func makeStore() throws -> ModelContainer {
        try FileManager.default.createDirectory(at: workspace, withIntermediateDirectories: true)
        let container = try TestContainerCreationLock().withLock { () throws(PersistenceError) in
            try PersistenceContainer(storeURL: storeURL()).makePersistentForTesting()
        }
        try insertOrder(id: "A0001", photos: photos, into: container)
        try insertOrder(id: "A0002", photos: [], into: container)

        let context = ModelContext(container)
        let campaign = Campaign(
            id: "campaign-1",
            name: "測試開團",
            openDate: firstDate,
            closeDate: nil,
            status: .ongoing,
            settledDate: nil,
            notes: ""
        )
        context.insert(CampaignRecord(campaign: campaign))
        context.insert(
            CampaignReminderRecord(
                campaignID: "campaign-1",
                eventIdentifier: "event-1",
                reminderTimestamp: firstDate
            )
        )
        context.insert(CategoryRecord(name: "類別甲"))
        context.insert(CategoryRecord(name: "類別乙"))
        context.insert(PaymentMethodRecord(name: "付款方式甲"))
        context.insert(OrderSourceRecord(name: "來源甲"))
        context.insert(ReconciliationStatusRecord(name: "對帳甲"))
        context.insert(
            FeeItemRecord(
                name: "手續費",
                calculation: FeeCalculation.fixedAmount.rawValue,
                rateBase: FeeRateBase.chargedAmount.rawValue,
                rounding: FeeRounding.unrounded.rawValue,
                defaultValue: 30,
                appliesToNewOrders: false
            )
        )
        context.insert(CurrencyMetadataRecord(code: "JPY", lastUpdated: firstDate))
        try context.save()
        return container
    }

    /// 取得要備份的資料庫檔案位置
    ///
    /// - Returns: 暫存目錄裡的檔案位置，檔案不一定存在
    func storeURL() -> URL {
        workspace.appending(path: "BuyLedger.store", directoryHint: .notDirectory)
    }

    /// 寫入一筆訂單並存檔
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - photos: 訂單照片
    ///   - container: 要寫入的資料庫容器
    /// - Throws: 存檔失敗時丟出 SwiftData 錯誤
    func insertOrder(id: String, photos: [Data], into container: ModelContainer) throws {
        let order = LedgerOrder(
            id: id,
            customer: LedgerCustomer(name: "測試客戶", initials: "TC", tier: .regular),
            status: .confirmed,
            currency: .twd,
            date: firstDate,
            items: [LedgerOrderItem(id: UUID(1), name: "測試商品", quantity: 1, unitPrice: 500)],
            itemCost: 500,
            domesticShipping: 60,
            internationalShipping: 0,
            foreignDomesticShipping: 0,
            chargedAmount: 700,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: "來源甲",
            categories: ["類別甲"],
            paymentMethod: "付款方式甲",
            notes: "",
            reconciliationStatus: "對帳甲",
            campaignNames: ["測試開團"],
            paymentReceiptStatus: .pending,
            photos: photos,
            mergedSourceIDs: [],
            feeEntries: []
        )
        let context = ModelContext(container)
        context.insert(OrderRecord(order: order))
        try context.save()
    }

    /// 建立備份工具，目前時間固定在第一次備份時間之後的指定秒數
    ///
    /// - Parameter seconds: 比第一次備份晚多少秒
    /// - Returns: 指向這個測試的資料庫與備份資料夾的工具
    func makeColdBackup(after seconds: TimeInterval = 0) -> MigrationColdBackup {
        let date = firstDate.addingTimeInterval(seconds)
        return MigrationColdBackup(storeURL: storeURL(), directory: backupsDirectory()) {
            date
        }
    }

    /// 取得存放冷備份的資料夾位置
    ///
    /// - Returns: 暫存目錄裡的資料夾位置，資料夾不一定存在
    func backupsDirectory() -> URL {
        workspace.appending(path: "MigrationBackups", directoryHint: .isDirectory)
    }

    /// 以目前時間寫一份落地備份
    ///
    /// - Parameter coldBackup: 使用的備份工具
    /// - Returns: 備份的目錄
    /// - Throws: 備份失敗時丟出 `MigrationBackupError`
    @discardableResult
    func writeLandingBackup(
        with coldBackup: MigrationColdBackup
    ) throws(MigrationBackupError) -> URL {
        try writeBackup(for: .retiredStoreImport, with: coldBackup)
    }

    /// 以目前時間寫一份指定用途的備份
    ///
    /// - Parameters:
    ///   - purpose: 備份的用途，決定目錄名的開頭
    ///   - coldBackup: 使用的備份工具
    /// - Returns: 備份的目錄
    /// - Throws: 備份失敗時丟出 `MigrationBackupError`
    @discardableResult
    func writeBackup(
        for purpose: MigrationBackupPurpose,
        with coldBackup: MigrationColdBackup
    ) throws(MigrationBackupError) -> URL {
        let name = coldBackup.makeName(for: purpose)
        try coldBackup.prepareBackup(named: name)
        return backupsDirectory().appending(path: name)
    }

    /// 列出目錄內的項目名稱，含隱藏項目
    ///
    /// - Parameter directory: 要列出的目錄
    /// - Returns: 依字母順序排列的名稱
    /// - Throws: 讀不到目錄時丟出檔案錯誤
    func contentNames(of directory: URL) throws -> [String] {
        try FileManager.default
            .contentsOfDirectory(atPath: directory.path(percentEncoded: false))
            .sorted()
    }

    /// 開一條唯讀連線並停在讀取交易，讓之後的寫入留在 `-wal`
    ///
    /// - Returns: 呼叫端負責關閉的連線
    /// - Throws: 開啟或查詢失敗時由 `#require` 丟出
    func beginReadTransaction() throws -> OpaquePointer {
        var pointer: OpaquePointer?
        let openCode = sqlite3_open_v2(
            storeURL().path(percentEncoded: false),
            &pointer,
            SQLITE_OPEN_READONLY,
            nil
        )
        try #require(openCode == SQLITE_OK)
        let database = try #require(pointer)
        let queryCode = sqlite3_exec(
            database,
            "BEGIN; SELECT count(*) FROM sqlite_master;",
            nil,
            nil,
            nil
        )
        try #require(queryCode == SQLITE_OK)
        return database
    }

    /// 把備份複製到別的目錄再用目前的結構開啟，避免 SwiftData 改寫備份本身
    ///
    /// - Parameter backup: 備份目錄
    /// - Returns: 開啟備份內容的容器
    /// - Throws: 複製或容器建立失敗時丟出錯誤
    func makeRestoredContainer(from backup: URL) throws -> ModelContainer {
        let directory = workspace.appending(path: "restored", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let restoredURL = directory.appending(path: "BuyLedger.store")
        try FileManager.default.copyItem(
            at: backup.appending(path: "BuyLedger.store"),
            to: restoredURL
        )
        return try TestContainerCreationLock().withLock { () throws(PersistenceError) in
            try PersistenceContainer(storeURL: restoredURL).makePersistentForTesting()
        }
    }

    /// 讀出每筆訂單的照片
    ///
    /// - Parameter container: 要讀取的資料庫容器
    /// - Returns: 以訂單編號為鍵的照片內容
    /// - Throws: 讀取失敗時丟出 SwiftData 錯誤
    func photosByOrderID(in container: ModelContainer) throws -> [String: [Data]] {
        let context = ModelContext(container)
        let records = try context.fetch(FetchDescriptor<OrderRecord>())
        return Dictionary(uniqueKeysWithValues: records.map { ($0.id, $0.photos) })
    }

    /// 讀出每種紀錄的筆數
    ///
    /// - Parameter container: 要讀取的資料庫容器
    /// - Returns: 以紀錄種類為鍵的筆數
    /// - Throws: 讀取失敗時丟出 SwiftData 錯誤
    func recordCounts(in container: ModelContainer) throws -> [String: Int] {
        let context = ModelContext(container)
        return try [
            "訂單": context.fetchCount(FetchDescriptor<OrderRecord>()),
            "開團": context.fetchCount(FetchDescriptor<CampaignRecord>()),
            "開團提醒": context.fetchCount(FetchDescriptor<CampaignReminderRecord>()),
            "商品類別": context.fetchCount(FetchDescriptor<CategoryRecord>()),
            "付款方式": context.fetchCount(FetchDescriptor<PaymentMethodRecord>()),
            "訂單來源": context.fetchCount(FetchDescriptor<OrderSourceRecord>()),
            "對帳狀態": context.fetchCount(FetchDescriptor<ReconciliationStatusRecord>()),
            "費用項目": context.fetchCount(FetchDescriptor<FeeItemRecord>()),
            "幣別資料": context.fetchCount(FetchDescriptor<CurrencyMetadataRecord>()),
        ]
    }

    /// 模擬備份寫到一半中斷，留下只有部分內容的暫存目錄
    ///
    /// - Throws: 目錄或檔案建立失敗時丟出檔案錯誤
    func writeUnfinishedBackup() throws {
        let directory = backupsDirectory().appending(path: ".partial-20231114T221000000Z")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data(repeating: 0x53, count: 512)
            .write(to: directory.appending(path: "BuyLedger.store"))
    }
}
