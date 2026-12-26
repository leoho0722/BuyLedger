//
//  LegacyLedgerExporterTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedMigration
import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// `LegacyLedgerExporter` 的單元測試，以真正的共用資料庫匯入
struct LegacyLedgerExporterTests {

    // spectra-scenario: legacy-store-import / The store is unchanged by an import
    // spectra-scenario: legacy-store-import / Photos cross as file paths
    // spectra-scenario: legacy-store-import / A successful import
    /// 驗證含照片、兩種幣別與合併訂單的帳本完整匯入，照片逐筆訂單讀取，SwiftData 沒有改變
    ///
    /// - Throws: 建立資料、使用共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func run_含照片與合併訂單的多幣別帳本_完整匯入且沒有改動SwiftData() async throws {
        // Given
        let container = try makeContainer(inserting: makeLedgerRecords())
        let checksumBeforeImport = try checksum(of: container)
        let database = LegacyDatabaseSpy(makeDatabase(container))
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport.makeEnvironment(in: directory)
        let session = environment.makeLegacyImportSession()

        // When
        let result = await makeExporter(database, in: directory).run(with: KotlinReference(session))

        // Then
        let ledger = environment.migrationLedger()
        let status = try #require(try await ledger.status())
        let expectedCounts: [DatasetEntity: Int] = [
            .category: 2,
            .paymentMethod: 1,
            .orderSource: 1,
            .reconciliationStatus: 1,
            .feeItem: 1,
            .campaign: 1,
            .campaignReminderLink: 1,
            .order: 3,
        ]
        #expect(result.outcome == .completed)
        #expect(result.findings == [])
        #expect(result.recordCounts == expectedCounts)
        #expect(recordCounts(status) == expectedCounts)
        #expect(status.importCompletedAtEpochMillis != nil)
        #expect(try photoFileNames(in: directory).count == 2)
        #expect(try stagedFileNames(session).isEmpty)
        // 一次讀出帳本，之後每筆訂單各讀一次照片
        #expect(database.readCount == 4)
        #expect(database.writeCount == 0)
        #expect(try checksum(of: container) == checksumBeforeImport)
        try await environment.close()
        try directory.remove()
    }

    /// 驗證 SwiftData 沒有保存商品的識別值，匯入後每一項商品各有不同的識別值
    ///
    /// - Throws: 建立資料、使用共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func run_訂單有多項商品_每一項各有不同的識別值() async throws {
        // Given
        let container = try makeContainer(
            inserting: ["A0001", "A0002"].map { id in
                OrderRecord(order: makeOrder(id, currency: .jpy, photos: []))
            }
        )
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport.makeEnvironment(in: directory)

        // When
        let result = await makeExporter(makeDatabase(container), in: directory).run(
            with: KotlinReference(environment.makeLegacyImportSession())
        )

        // Then
        #expect(result.outcome == .completed)
        let itemIDs = try storedValues("SELECT id FROM OrderItem", in: directory)
        #expect(itemIDs.count == 4)
        #expect(Set(itemIDs).count == 4)
        try await environment.close()
        try directory.remove()
    }

    // spectra-scenario: legacy-store-import / The user edits an order during the import
    /// 驗證讀出帳本之後才修改與新增的訂單不在這次匯入內，匯入仍然完成，修改留在 SwiftData
    ///
    /// - Throws: 建立資料、使用共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func run_讀出帳本之後修改訂單_只匯入讀出的內容() async throws {
        // Given
        let container = try makeContainer(
            inserting: [OrderRecord(order: .fixture(id: "A0001", notes: "before"))]
        )
        let checksumBeforeImport = try checksum(of: container)
        let database = LegacyDatabaseSpy(makeDatabase(container)) {
            let context = ModelContext(container)
            context.insert(OrderRecord(order: .fixture(id: "A0002")))
            do {
                try context.fetch(FetchDescriptor<OrderRecord>())
                    .filter { $0.id == "A0001" }
                    .forEach { $0.notes = "after" }
                try context.save()
            } catch {
                Issue.record(error)
            }
        }
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport.makeEnvironment(in: directory)

        // When
        let result = await makeExporter(database, in: directory).run(
            with: KotlinReference(environment.makeLegacyImportSession())
        )

        // Then
        let status = try #require(try await environment.migrationLedger().status())
        #expect(result.outcome == .completed)
        #expect(status.recordCounts.orders == 1)
        #expect(try storedValues("SELECT notes FROM LedgerOrder", in: directory) == ["before"])
        #expect(
            try storedValues(
                "SELECT value FROM MigrationMeta WHERE key = 'importSourceChecksum'",
                in: directory
            ) == [checksumBeforeImport]
        )
        #expect(try orderIDs(in: container) == ["A0001", "A0002"])
        #expect(try orderNotes("A0001", in: container) == "after")
        try await environment.close()
        try directory.remove()
    }

    /// 驗證讀出帳本之後的存檔不等匯入，沒有寫進共用資料庫的這一筆在匯入完成後仍是疑點
    ///
    /// - Throws: 建立資料、使用共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.hangLimit))
    func run_讀出帳本之後存檔_匯入完成後仍有疑點() async throws {
        // Given
        let container = try makeContainer(
            inserting: [OrderRecord(order: .fixture(id: "A0001", photos: [Data([1])]))]
        )
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport.makeEnvironment(in: directory)
        let coordinator = makeExporter(makeDatabase(container), in: directory).coordinator
        let writeCanStart = Signal()
        let write = Task {
            await writeCanStart.wait()
            await coordinator.markUnverified()
        }
        let database = LegacyDatabaseSpy(makeDatabase(container)) {
            writeCanStart.send()
        }
        let exporter = LegacyLedgerExporter(
            database: database,
            coordinator: coordinator,
            makeUUID: { UUID() },
            appVersion: "2.7.0 (1)"
        )

        // When
        let result = await exporter.run(
            with: KotlinReference(environment.makeLegacyImportSession())
        )
        await write.value
        await coordinator.waitUntilIdle()

        // Then
        #expect(result.outcome == .completed)
        #expect(coordinator.permission == .shadow)
        #expect(coordinator.suspicion == .lostWrites)
        try await environment.close()
        try directory.remove()
    }

    /// 驗證讀出帳本之後才刪除的訂單以沒有照片的內容匯入
    ///
    /// - Throws: 建立資料、使用共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func run_讀出帳本之後刪除訂單_匯入沒有照片的訂單() async throws {
        // Given
        let container = try makeContainer(
            inserting: [OrderRecord(order: .fixture(id: "A0001", photos: [Data([1])]))]
        )
        let database = LegacyDatabaseSpy(makeDatabase(container)) {
            let context = ModelContext(container)
            do {
                try context.delete(model: OrderRecord.self)
                try context.save()
            } catch {
                Issue.record(error)
            }
        }
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport.makeEnvironment(in: directory)

        // When
        let result = await makeExporter(database, in: directory).run(
            with: KotlinReference(environment.makeLegacyImportSession())
        )

        // Then
        let status = try #require(try await environment.migrationLedger().status())
        #expect(result.outcome == .completed)
        #expect(status.recordCounts.orders == 1)
        #expect(try photoFileNames(in: directory).isEmpty)
        try await environment.close()
        try directory.remove()
    }

    // spectra-scenario: legacy-store-import / Duplicate order identifiers
    // spectra-scenario: legacy-store-import / Two categories with the same name
    /// 驗證每一種要中止的問題都不寫入任何紀錄，只記錄一筆不含姓名與名稱的問題
    ///
    /// - Parameter code: 要中止匯入的問題種類
    /// - Throws: 建立資料、使用共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: LegacyLedgerFinding.Code.allCases.filter(\.abortsImport))
    func run_要中止的問題_不匯入並記錄不含名稱的問題(code: LegacyLedgerFinding.Code) async throws {
        // Given
        let anomaly = try #require(makeAnomaly(code))
        let container = try makeContainer(inserting: anomaly.records)
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport.makeEnvironment(in: directory)

        // When
        let result = await makeExporter(makeDatabase(container), in: directory).run(
            with: KotlinReference(environment.makeLegacyImportSession())
        )

        // Then
        let status = try #require(try await environment.migrationLedger().status())
        let issue = try #require(status.issues.first)
        let issueText = [issue.code, issue.entity, issue.reference, issue.detail].joined()
        #expect(result.outcome == .anomaliesFound)
        #expect(result.findings.map(\.code) == [code])
        #expect(status.issues.count == 1)
        #expect(issue.code == code.rawValue)
        #expect(issue.reference == anomaly.reference)
        #expect(!issueText.contains("Amy"))
        #expect(!issueText.contains("Snacks"))
        #expect(recordCounts(status).values.allSatisfy { $0 == 0 })
        #expect(status.importConsecutiveFailures == 1)
        try await environment.close()
        try directory.remove()
    }

    // spectra-scenario: legacy-store-import / Category names that differ only in letter case
    // spectra-scenario: legacy-store-import / The same category name in two Unicode forms
    /// 驗證只差大小寫或 Unicode 寫法的類別都原樣匯入，並記錄不含名稱的問題
    ///
    /// - Parameters:
    ///   - names: 兩個類別的名稱
    ///   - code: 預期記錄的問題
    /// - Throws: 建立資料、使用共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(
        arguments: [
            (["Snacks", "snacks"], LegacyLedgerFinding.Code.caseOnlyNameDifference),
            (["\u{304C}", "\u{304B}\u{3099}"], LegacyLedgerFinding.Code.mixedUnicodeForm),
        ]
    )
    func run_類別名稱只差寫法_原樣匯入並記錄(
        names: [String],
        code: LegacyLedgerFinding.Code
    ) async throws {
        // Given
        let container = try makeContainer(inserting: names.map { CategoryRecord(name: $0) })
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport.makeEnvironment(in: directory)

        // When
        let result = await makeExporter(makeDatabase(container), in: directory).run(
            with: KotlinReference(environment.makeLegacyImportSession())
        )

        // Then
        let status = try #require(try await environment.migrationLedger().status())
        #expect(result.outcome == .completed)
        #expect(status.recordCounts.categories == 2)
        #expect(status.issues.map(\.code) == [code.rawValue])
        #expect(status.issues.map(\.reference) == ["#1, #2"])
        try await environment.close()
        try directory.remove()
    }

    /// 驗證照片讀不出來時中止匯入，算作一次失敗，而且沒有留下紀錄
    ///
    /// - Throws: 建立資料、使用共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func run_照片讀取失敗_中止並算作一次失敗() async throws {
        // Given
        let container = try makeContainer(inserting: [OrderRecord(order: .fixture(id: "A0001"))])
        let database = LegacyDatabaseSpy(makeDatabase(container), failingFromRead: 2)
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport.makeEnvironment(in: directory)

        let exporter = makeExporter(database, in: directory)

        // When
        let result = await exporter.run(
            with: KotlinReference(environment.makeLegacyImportSession())
        )

        // Then
        let status = try #require(try await environment.migrationLedger().status())
        #expect(result.outcome == .exportFailed)
        #expect(exporter.coordinator.permission == .primaryOnly)
        #expect(result.recordCounts[.order] == 1)
        #expect(status.importConsecutiveFailures == 1)
        #expect(status.recordCounts.orders == 0)
        try await environment.close()
        try directory.remove()
    }

    /// 驗證共用資料庫無法建立時不讀 SwiftData
    ///
    /// - Throws: 建立資料、使用共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func run_共用資料庫無法建立_不讀取SwiftData() async throws {
        // Given
        let database = LegacyDatabaseSpy(makeDatabase(try makeContainer(inserting: [])))
        let directory = try TemporaryLedgerDirectory()
        // 目錄的位置已經有一個檔案，資料庫就建立不起來
        try Data().write(to: directory.locations.sharedDatabaseDirectory)
        let environment = SharedLedgerTestSupport.makeEnvironment(in: directory)

        // When
        let result = await makeExporter(database, in: directory).run(
            with: KotlinReference(environment.makeLegacyImportSession())
        )

        // Then
        let expected = LegacyImportResult(
            outcome: .ledgerUnavailable,
            recordCounts: [:],
            findings: []
        )
        #expect(result == expected)
        #expect(database.readCount == 0)
        try await environment.close()
        try directory.remove()
    }
}

// MARK: - Private Method

private extension LegacyLedgerExporterTests {

    /// 建立匯出器，識別碼依序遞增
    ///
    /// - Parameters:
    ///   - database: 要讀出的帳本
    ///   - directory: 放序號檔的目錄
    /// - Returns: 匯出器
    func makeExporter(
        _ database: any BuyLedgerDatabaseProtocol,
        in directory: TemporaryLedgerDirectory
    ) -> LegacyLedgerExporter {
        let identifiers = UUIDSequence()
        return LegacyLedgerExporter(
            database: database,
            coordinator: LedgerWriteCoordinator(
                stateStore: MigrationStateStoreTestSupport.makeStore(
                    in: directory.locations.rootDirectory
                ),
                writer: KotlinReference(
                    SharedLedgerTestSupport.makeEnvironment(in: directory).ledgerWriter()
                ),
                writeBackPriority: .userInitiated
            ),
            makeUUID: { identifiers.next() },
            appVersion: "2.7.0 (1)"
        )
    }

    /// 建立記憶體資料庫並寫入紀錄
    ///
    /// - Parameter records: 要寫入的紀錄
    /// - Returns: 已儲存全部紀錄的資料庫
    /// - Throws: 儲存失敗時丟出錯誤
    func makeContainer(inserting records: [any PersistentModel]) throws -> ModelContainer {
        let container = TestContainerCreationLock.withLock {
            PersistenceContainer.makeInMemory(for: .testing)
        }
        let context = ModelContext(container)
        for record in records {
            context.insert(record)
        }
        try context.save()
        return container
    }

    /// 以容器建立正式程式使用的資料庫
    ///
    /// - Parameter container: SwiftData 的容器
    /// - Returns: 正式程式使用的資料庫
    func makeDatabase(_ container: ModelContainer) -> BuyLedgerDatabase {
        BuyLedgerDatabase(modelContainer: container, storeLocation: .inMemory)
    }

    /// 建立每一種紀錄都有、彼此一致的帳本
    ///
    /// - Returns: 三筆訂單共三張照片，其中兩張內容相同
    func makeLedgerRecords() -> [any PersistentModel] {
        let orderSource = OrderSourceRecord(name: "Shop")
        orderSource.fees = [PersistedFeeItemValue(feeItemName: "Tax", value: 1.5)]
        orderSource.acceptedPaymentMethods = [
            PersistedAcceptedPaymentMethod(
                paymentMethodName: "Card",
                fees: [PersistedFeeItemValue(feeItemName: "Tax", value: 2)]
            ),
        ]
        let photo = Data([1, 2, 3])
        return [
            CategoryRecord(name: "Snacks"),
            CategoryRecord(name: "Drinks"),
            PaymentMethodRecord(name: "Card", isCardless: true, isBankTransfer: false),
            orderSource,
            ReconciliationStatusRecord(name: "Done"),
            FeeItemRecord(
                name: "Tax",
                calculation: FeeCalculation.rate.rawValue,
                rateBase: FeeRateBase.chargedAmount.rawValue,
                rounding: FeeRounding.unrounded.rawValue,
                defaultValue: 1.5,
                appliesToNewOrders: true
            ),
            CampaignRecord(campaign: .fixture(id: "C1", name: "Spring")),
            CampaignReminderRecord(
                campaignID: "C1",
                eventIdentifier: "E1",
                reminderTimestamp: Date(timeIntervalSince1970: 4_000.1234)
            ),
            OrderRecord(order: makeOrder("A0002", currency: .jpy, photos: [photo, Data([4])])),
            OrderRecord(
                order: makeOrder("A0001", currency: .usd, photos: [photo], mergedSourceIDs: ["A9"])
            ),
            OrderRecord(order: makeOrder("A0003", currency: .jpy, photos: [])),
        ]
    }

    /// 建立每個欄位都有值的訂單
    ///
    /// - Parameters:
    ///   - id: 編號
    ///   - currency: 幣別
    ///   - photos: 照片
    ///   - mergedSourceIDs: 合併來源訂單編號
    /// - Returns: 使用 `makeLedgerRecords()` 主檔的訂單
    func makeOrder(
        _ id: String,
        currency: CurrencyCode,
        photos: [Data],
        mergedSourceIDs: [String] = []
    ) -> LedgerOrder {
        .fixture(
            id: id,
            customer: LedgerCustomer(name: "Amy", initials: "AM", tier: .vip),
            currency: currency,
            date: Date(timeIntervalSince1970: 5_000.6789),
            items: [
                LedgerOrderItem(id: UUID(0), name: "Matcha", quantity: 2, unitPrice: 120.5),
                LedgerOrderItem(id: UUID(1), name: "Sencha", quantity: 1, unitPrice: 80),
            ],
            itemCost: 321.25,
            domesticShipping: 60,
            chargedAmount: 1_000,
            orderSource: "Shop",
            categories: ["Snacks", "Drinks"],
            paymentMethod: "Card",
            notes: "fragile\n\"A\"",
            reconciliationStatus: "Done",
            campaignNames: ["Spring"],
            photos: photos,
            mergedSourceIDs: mergedSourceIDs,
            feeEntries: [
                OrderFeeEntry(
                    name: "Tax",
                    calculation: .rate,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    value: 1.5,
                    origin: .other
                ),
            ]
        )
    }

    /// 建立只有一個問題的帳本
    ///
    /// - Parameter code: 要中止匯入的問題種類
    /// - Returns: 帳本的紀錄與問題指出的紀錄；不會中止的種類為 `nil`
    func makeAnomaly(
        _ code: LegacyLedgerFinding.Code
    ) -> (records: [any PersistentModel], reference: String)? {
        let customer = LedgerCustomer(name: "Amy", initials: "AM", tier: .regular)
        /// 建立編號固定為 `A0001` 的訂單
        ///
        /// - Parameter items: 訂單的品項
        /// - Returns: 還沒寫入資料庫的訂單
        func makeOrderRecord(items: [LedgerOrderItem] = []) -> OrderRecord {
            OrderRecord(
                order: .fixture(
                    id: "A0001",
                    customer: customer,
                    items: items,
                    orderSource: "",
                    paymentMethod: ""
                )
            )
        }

        switch code {
        case .duplicateOrderID:
            return ([makeOrderRecord(), makeOrderRecord()], "A0001")

        case .duplicateCampaignID:
            let campaign = Campaign.fixture(id: "C1", name: "Snacks")
            return ([CampaignRecord(campaign: campaign), CampaignRecord(campaign: campaign)], "C1")

        case .duplicateCampaignName:
            let campaigns = ["C1", "C2"].map { Campaign.fixture(id: $0, name: "Snacks") }
            return (campaigns.map { CampaignRecord(campaign: $0) }, "C1, C2")

        case .duplicateReferenceName:
            return ([CategoryRecord(name: "Snacks"), CategoryRecord(name: "Snacks")], "#1, #2")

        case .unknownEnumValue:
            let order = makeOrderRecord()
            order.paymentReceiptStatus = "unknown"
            return ([order], "A0001")

        case .invalidAmount:
            let order = makeOrderRecord()
            order.chargedAmount = Decimal(sign: .plus, exponent: 40, significand: 1)
            return ([order], "A0001")

        case .quantityOutOfRange:
            let item = LedgerOrderItem(
                id: UUID(0),
                name: "Snacks",
                quantity: Int(Int32.max) + 1,
                unitPrice: 1
            )
            return ([makeOrderRecord(items: [item])], "A0001")

        case .caseOnlyNameDifference, .missingReference, .multipleReminderLinks, .mixedUnicodeForm:
            return nil
        }
    }

    /// 計算 SwiftData 帳本的 checksum，包含照片
    ///
    /// - Parameter container: SwiftData 的容器
    /// - Returns: 整個帳本的 checksum
    /// - Throws: 讀取失敗時丟出錯誤
    func checksum(of container: ModelContainer) throws -> String {
        let snapshot = try LegacyLedgerSnapshot(includingPhotoHashesIn: container)
        return LedgerDatasetChecksum(snapshot: snapshot).report().checksum
    }

    /// 讀出 SwiftData 全部訂單的編號
    ///
    /// - Parameter container: SwiftData 的容器
    /// - Returns: 依編號排序的訂單編號
    /// - Throws: 讀取失敗時丟出錯誤
    func orderIDs(in container: ModelContainer) throws -> [String] {
        try BuyLedgerDatabaseTestSupport.orderIDs(in: ModelContext(container)).sorted()
    }

    /// 讀出 SwiftData 一筆訂單的備註
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - container: SwiftData 的容器
    /// - Returns: 備註，沒有這筆訂單時為 `nil`
    /// - Throws: 讀取失敗時丟出錯誤
    func orderNotes(_ id: String, in container: ModelContainer) throws -> String? {
        try ModelContext(container).fetch(FetchDescriptor<OrderRecord>())
            .first { $0.id == id }?
            .notes
    }

    /// 直接查詢共用資料庫的檔案
    ///
    /// - Parameters:
    ///   - statement: 只取第一欄的查詢
    ///   - directory: 測試的暫存目錄
    /// - Returns: 每一列第一欄的文字
    /// - Throws: 開啟資料庫或查詢失敗時丟出錯誤
    func storedValues(
        _ statement: String,
        in directory: TemporaryLedgerDirectory
    ) throws -> [String] {
        try SQLiteTestDatabase.firstColumnValues(
            of: statement,
            at: directory.locations.sharedDatabaseDirectory
                .appending(path: "BuyLedger-shared.db")
        )
    }

    /// 共用資料庫裡每一種紀錄的筆數
    ///
    /// - Parameter status: 共用資料庫的遷移狀態
    /// - Returns: 每一種紀錄的筆數
    func recordCounts(_ status: SharedMigration.MigrationLedgerStatus) -> [DatasetEntity: Int] {
        let counts = status.recordCounts
        return [
            .category: Int(counts.categories),
            .paymentMethod: Int(counts.paymentMethods),
            .orderSource: Int(counts.orderSources),
            .reconciliationStatus: Int(counts.reconciliationStatuses),
            .feeItem: Int(counts.feeItems),
            .campaign: Int(counts.campaigns),
            .campaignReminderLink: Int(counts.reminderLinks),
            .order: Int(counts.orders),
        ]
    }

    /// 已經放好的照片檔
    ///
    /// - Parameter directory: 測試的暫存目錄
    /// - Returns: 照片目錄裡的檔名，不含隱藏檔與暫存目錄
    /// - Throws: 讀取目錄失敗時丟出錯誤
    func photoFileNames(in directory: TemporaryLedgerDirectory) throws -> [String] {
        try FileManager.default.contentsOfDirectory(
            at: directory.locations.photosDirectory,
            includingPropertiesForKeys: nil,
            options: .skipsHiddenFiles
        ).map(\.lastPathComponent)
    }

    /// 還留在暫存目錄的照片檔
    ///
    /// - Parameter session: 匯入
    /// - Returns: 暫存目錄裡的檔名
    /// - Throws: 讀取目錄失敗時丟出錯誤
    func stagedFileNames(_ session: SharedMigration.LegacyImportSession) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: session.photoStagingDirectory)
    }
}
