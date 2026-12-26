//
//  ReverseAlignmentTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// `ReverseAlignment` 的單元測試，使用真的共用資料庫與記憶體中的 SwiftData
struct ReverseAlignmentTests {

    // MARK: - Properties

    /// 共用資料庫的照片
    private let firstPhoto = Data([1, 2, 3])

    /// 共用資料庫的另一張照片
    private let secondPhoto = Data([4, 5, 6])

    /// 內容和共用資料庫不同的照片
    private let otherPhoto = Data([7, 8, 9])

    /// 改動之前的冷備份目錄名
    private let backupName = "landing-20261224T093015123Z"

    /// 驗證多一筆訂單、少一筆主檔與照片不同都寫回，之後兩邊的 checksum 相同
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func align_三種差異_對齊後兩邊的checksum相同() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed(
                [.fixture(id: "A2", photos: [otherPhoto])],
                categories: ["美妝", "舊類別"],
                database: database
            )
            try await AlignmentTestSupport.saveSharedOrders(
                [
                    .fixture(id: "A1", photos: [firstPhoto]),
                    .fixture(id: "A2", photos: [secondPhoto, firstPhoto]),
                ],
                in: environment
            )
            try await AlignmentTestSupport.addSharedCategories(["美妝"], in: environment)
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            let recorder = OrderWriteRecordingDatabase(database)
            let alignment = makeAlignment(recorder, in: environment)

            // When
            let outcome = try await alignment.align(
                to: snapshot,
                status: makeStatus(),
                missingPhotos: [:],
                backupName: backupName
            )

            // Then
            let remainingDifferences = try await alignment.remainingDifferences(
                from: snapshot,
                missingPhotos: [:]
            )
            #expect(outcome == makeAligned(inserted: 1, updated: 1, removed: 1))
            #expect(remainingDifferences == [])
            #expect(
                recorder.writes == [
                    makeWrite(inserted: ["A1"]),
                    makeWrite(updated: ["A1", "A2"]),
                ]
            )
            try await expectEqualChecksums(database, snapshot, in: environment)
        }
    }

    /// 驗證每一種紀錄的新增、更新與刪除都在同一次寫入完成，重複的提醒只留下共用資料庫有的筆數
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func align_每一種紀錄都不同_在一次寫入內改成相同() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await seedOutdatedRecords(in: database)
            try await saveSharedRecords(in: environment)
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            let recorder = OrderWriteRecordingDatabase(database)

            // When
            let outcome = try await makeAlignment(recorder, in: environment).align(
                to: snapshot,
                status: makeStatus(),
                missingPhotos: [:],
                backupName: backupName
            )

            // Then
            #expect(outcome == makeAligned(inserted: 4, updated: 5, removed: 4))
            #expect(recorder.writes == [makeWrite(updated: ["A1"])])
            try await expectEqualChecksums(database, snapshot, in: environment)
        }
    }

    /// 驗證每一筆刪除都先留下紀錄，訂單與開團記編號，主檔只記位置而沒有名稱
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func align_共用資料庫沒有的紀錄_刪除並留下不含名稱的紀錄() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed(
                [.fixture(id: "A1"), .fixture(id: "A9")],
                categories: ["美妝", "舊類別"],
                database: database
            )
            try await database.write { context throws(PersistenceError) in
                context.insert(CampaignRecord(campaign: .fixture(id: "C9", name: "舊開團")))
            }
            try await AlignmentTestSupport.saveSharedOrders([.fixture(id: "A1")], in: environment)
            try await AlignmentTestSupport.addSharedCategories(["美妝"], in: environment)
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)

            // When
            let outcome = try await makeAlignment(database, in: environment).align(
                to: snapshot,
                status: makeStatus(),
                missingPhotos: [:],
                backupName: backupName
            )

            // Then
            let issues = try await AlignmentTestSupport.recordedIssues(in: environment)
            #expect(outcome == makeAligned(removed: 3))
            #expect(
                issues == [
                    makeRemoval(entity: "category", reference: "#2"),
                    makeRemoval(entity: "campaign", reference: "C9"),
                    makeRemoval(entity: "order", reference: "A9"),
                ]
            )
            try await expectEqualChecksums(database, snapshot, in: environment)
        }
    }

    /// 驗證共用資料庫沒有匯入完成的標記時拒絕，沒有寫入也沒有留下刪除的紀錄
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func align_沒有匯入完成的標記_拒絕且沒有寫入() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed([.fixture(id: "A1")], database: database)
            try await AlignmentTestSupport.saveSharedOrders([.fixture(id: "A2")], in: environment)
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            let recorder = OrderWriteRecordingDatabase(database)

            // When
            let outcome = try await makeAlignment(recorder, in: environment).align(
                to: snapshot,
                status: makeStatus(importCompletedAt: nil),
                missingPhotos: [:],
                backupName: backupName
            )

            // Then
            #expect(outcome == .refused(.importNotCompleted))
            #expect(recorder.writeCount == 0)
            #expect(try await AlignmentTestSupport.recordedIssues(in: environment) == [])
        }
    }

    /// 驗證共用資料庫沒有訂單而 SwiftData 有時拒絕，沒有寫入也沒有留下刪除的紀錄
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func align_只有SwiftData有訂單_拒絕且沒有寫入() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed([.fixture(id: "A1")], database: database)
            try await AlignmentTestSupport.addSharedCategories(["美妝"], in: environment)
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            let recorder = OrderWriteRecordingDatabase(database)

            // When
            let outcome = try await makeAlignment(recorder, in: environment).align(
                to: snapshot,
                status: makeStatus(),
                missingPhotos: [:],
                backupName: backupName
            )

            // Then
            #expect(outcome == .refused(.sharedOrdersMissing))
            #expect(recorder.writeCount == 0)
            #expect(try await AlignmentTestSupport.recordedIssues(in: environment) == [])
        }
    }

    /// 驗證兩邊都沒有訂單時仍然對齊其他紀錄
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func align_兩邊都沒有訂單_對齊其他紀錄() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await AlignmentTestSupport.addSharedCategories(["美妝"], in: environment)
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)

            // When
            let outcome = try await makeAlignment(database, in: environment).align(
                to: snapshot,
                status: makeStatus(),
                missingPhotos: [:],
                backupName: backupName
            )

            // Then
            #expect(outcome == makeAligned(inserted: 1))
            try await expectEqualChecksums(database, snapshot, in: environment)
        }
    }

    /// 驗證兩邊已經相同時不寫入
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func align_兩邊相同_不寫入() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let order = LedgerOrder.fixture(id: "A1", photos: [firstPhoto])
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed([order], database: database)
            try await AlignmentTestSupport.saveSharedOrders([order], in: environment)
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            let recorder = OrderWriteRecordingDatabase(database)

            // When
            let outcome = try await makeAlignment(recorder, in: environment).align(
                to: snapshot,
                status: makeStatus(),
                missingPhotos: [:],
                backupName: backupName
            )

            // Then
            #expect(outcome == makeAligned())
            #expect(recorder.writeCount == 0)
        }
    }

    /// 驗證名稱只差 Unicode 寫法的主檔不會被當成同一筆，SwiftData 換成共用資料庫的寫法
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func align_主檔名稱只差Unicode寫法_換成共用資料庫的寫法() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed(categories: ["Caf\u{E9}"], database: database)
            try await AlignmentTestSupport.addSharedCategories(["Cafe\u{301}"], in: environment)
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)

            // When
            let outcome = try await makeAlignment(database, in: environment).align(
                to: snapshot,
                status: makeStatus(),
                missingPhotos: [:],
                backupName: backupName
            )

            // Then
            let issues = try await AlignmentTestSupport.recordedIssues(in: environment)
            #expect(outcome == makeAligned(inserted: 1, removed: 1))
            #expect(issues == [makeRemoval(entity: "category", reference: "#1")])
            try await expectEqualChecksums(database, snapshot, in: environment)
        }
    }

    /// 驗證訂單的欄位只差 Unicode 寫法時也會更新
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func align_訂單備註只差Unicode寫法_換成共用資料庫的寫法() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed(
                [.fixture(id: "A1", notes: "Caf\u{E9}")],
                database: database
            )
            try await AlignmentTestSupport.saveSharedOrders(
                [.fixture(id: "A1", notes: "Cafe\u{301}")],
                in: environment
            )
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)

            // When
            let outcome = try await makeAlignment(database, in: environment).align(
                to: snapshot,
                status: makeStatus(),
                missingPhotos: [:],
                backupName: backupName
            )

            // Then
            #expect(outcome == makeAligned(updated: 1))
            try await expectEqualChecksums(database, snapshot, in: environment)
        }
    }

    /// 驗證 SwiftData 有編號重複的訂單時只留下一筆，內容與照片都和共用資料庫相同
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func align_SwiftData有編號重複的訂單_只留下一筆() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed(
                [.fixture(id: "A1", notes: "舊", photos: [otherPhoto]), .fixture(id: "A1")],
                database: database
            )
            try await AlignmentTestSupport.saveSharedOrders(
                [.fixture(id: "A1", photos: [firstPhoto])],
                in: environment
            )
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)

            // When
            let outcome = try await makeAlignment(database, in: environment).align(
                to: snapshot,
                status: makeStatus(),
                missingPhotos: [:],
                backupName: backupName
            )

            // Then
            let issues = try await AlignmentTestSupport.recordedIssues(in: environment)
            #expect(outcome == makeAligned(updated: 1, removed: 1))
            #expect(issues == [makeRemoval(entity: "order", reference: "A1")])
            try await expectEqualChecksums(database, snapshot, in: environment)
        }
    }

    /// 驗證共用資料庫缺少照片的訂單保留 SwiftData 的照片，它的其他欄位與別的訂單仍然更新
    ///
    /// - Throws: 建立資料、使用共用資料庫或刪除照片檔失敗時丟出錯誤
    @Test
    func align_訂單的照片找不到_只保留那筆訂單的照片() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed(
                [.fixture(id: "A1", notes: "舊", photos: [otherPhoto]), .fixture(id: "A2")],
                database: database
            )
            try await AlignmentTestSupport.saveSharedOrders(
                [
                    .fixture(id: "A1", notes: "新", photos: [firstPhoto]),
                    .fixture(id: "A2", photos: [secondPhoto]),
                ],
                in: environment
            )
            try FileManager.default.removeItem(
                at: AlignmentTestSupport.sharedPhotoURL(of: firstPhoto, in: environment)
            )
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            let alignment = makeAlignment(database, in: environment)
            let missingPhotos = [LedgerDifference.Key("A1"): Set([firstPhoto.sha256])]

            // When
            let outcome = try await alignment.align(
                to: snapshot,
                status: makeStatus(),
                missingPhotos: missingPhotos,
                backupName: backupName
            )

            // Then
            let remainingDifferences = try await alignment.remainingDifferences(
                from: snapshot,
                missingPhotos: missingPhotos
            )
            let firstOrder = try await OrderServiceTestSupport.fetchOrder(id: "A1", from: database)
            let secondOrder = try await OrderServiceTestSupport.fetchOrder(id: "A2", from: database)
            #expect(outcome == makeAligned(updated: 2))
            #expect(remainingDifferences == [])
            #expect(firstOrder?.notes == "新")
            #expect(firstOrder?.photos == [otherPhoto])
            #expect(secondOrder?.photos == [secondPhoto])
        }
    }

    // spectra-scenario: shadow-dual-write / A photo file is missing from both stores
    /// 驗證訂單只有一張照片找不到時，其餘的照片依原本的順序寫進已有的訂單與新增的訂單
    ///
    /// - Throws: 建立資料、使用共用資料庫或刪除照片檔失敗時丟出錯誤
    @Test
    func align_訂單只有一張照片找不到_其餘的照片照常寫入() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let thirdPhoto = Data([10, 11, 12])
            let photos = [firstPhoto, secondPhoto, thirdPhoto]
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed(
                [.fixture(id: "A1", photos: [otherPhoto])],
                database: database
            )
            try await AlignmentTestSupport.saveSharedOrders(
                [.fixture(id: "A1", photos: photos), .fixture(id: "A2", photos: photos)],
                in: environment
            )
            try FileManager.default.removeItem(
                at: AlignmentTestSupport.sharedPhotoURL(of: firstPhoto, in: environment)
            )
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            let alignment = makeAlignment(database, in: environment)
            let missingHashes = Set([firstPhoto.sha256])
            let missingPhotos = [
                LedgerDifference.Key("A1"): missingHashes,
                LedgerDifference.Key("A2"): missingHashes,
            ]

            // When
            let outcome = try await alignment.align(
                to: snapshot,
                status: makeStatus(),
                missingPhotos: missingPhotos,
                backupName: backupName
            )

            // Then
            let remainingDifferences = try await alignment.remainingDifferences(
                from: snapshot,
                missingPhotos: missingPhotos
            )
            let firstOrder = try await OrderServiceTestSupport.fetchOrder(id: "A1", from: database)
            let secondOrder = try await OrderServiceTestSupport.fetchOrder(id: "A2", from: database)
            #expect(outcome == makeAligned(inserted: 1, updated: 1))
            #expect(remainingDifferences == [])
            #expect(firstOrder?.photos == [secondPhoto, thirdPhoto])
            #expect(secondOrder?.photos == [secondPhoto, thirdPhoto])
        }
    }

    /// 驗證其餘的照片還沒寫進 SwiftData 時，即使有一張照片找不到仍然算不同
    ///
    /// - Throws: 建立資料、使用共用資料庫或刪除照片檔失敗時丟出錯誤
    @Test
    func remainingDifferences_其餘的照片沒有寫入_仍然不同() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed([.fixture(id: "A1")], database: database)
            try await AlignmentTestSupport.saveSharedOrders(
                [.fixture(id: "A1", photos: [firstPhoto, secondPhoto])],
                in: environment
            )
            try FileManager.default.removeItem(
                at: AlignmentTestSupport.sharedPhotoURL(of: firstPhoto, in: environment)
            )
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)

            // When
            let remainingDifferences = try await makeAlignment(database, in: environment)
                .remainingDifferences(
                    from: snapshot,
                    missingPhotos: [LedgerDifference.Key("A1"): Set([firstPhoto.sha256])]
                )

            // Then
            #expect(remainingDifferences.map(\.key) == [LedgerDifference.Key("A1")])
            #expect(remainingDifferences.map(\.kind) == [.changed(fieldNames: ["photos"])])
        }
    }

    /// 驗證兩次寫回刪除同一個位置的主檔時各留一筆紀錄，備份名稱分得出是哪一次
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func align_兩次刪除同一個位置_各留一筆紀錄() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let laterBackupName = "landing-20270105T080000000Z"
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            let alignment = makeAlignment(database, in: environment)
            try await OrderServiceTestSupport.seed(categories: ["舊類別"], database: database)
            _ = try await alignment.align(
                to: snapshot,
                status: makeStatus(),
                missingPhotos: [:],
                backupName: backupName
            )
            try await OrderServiceTestSupport.seed(categories: ["另一個類別"], database: database)

            // When
            let outcome = try await alignment.align(
                to: snapshot,
                status: makeStatus(),
                missingPhotos: [:],
                backupName: laterBackupName
            )

            // Then
            let issues = try await AlignmentTestSupport.recordedIssues(in: environment)
            #expect(outcome == makeAligned(removed: 1))
            #expect(issues.map(\.reference) == ["#1", "#1"])
            #expect(issues.map(\.detail) == [backupName, laterBackupName])
        }
    }

    /// 驗證共用資料庫的照片檔內容不符時停止，不把毀損的照片寫進 SwiftData
    ///
    /// - Throws: 建立資料、使用共用資料庫或寫入照片檔失敗時丟出錯誤
    @Test
    func align_照片檔的內容毀損_停止且不改動照片() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed(
                [.fixture(id: "A1", photos: [otherPhoto])],
                database: database
            )
            try await AlignmentTestSupport.saveSharedOrders(
                [.fixture(id: "A1", photos: [firstPhoto])],
                in: environment
            )
            try Data([9, 9, 9]).write(
                to: AlignmentTestSupport.sharedPhotoURL(of: firstPhoto, in: environment)
            )
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            let recorder = OrderWriteRecordingDatabase(database)
            let alignment = makeAlignment(recorder, in: environment)

            // When
            let alignmentError = await #expect(throws: PersistenceError.self) {
                try await alignment.align(
                    to: snapshot,
                    status: makeStatus(),
                    missingPhotos: [:],
                    backupName: backupName
                )
            }
            let verificationError = await #expect(throws: PersistenceError.self) {
                try await alignment.remainingDifferences(from: snapshot, missingPhotos: [:])
            }

            // Then
            let order = try await OrderServiceTestSupport.fetchOrder(id: "A1", from: database)
            #expect(alignmentError?.resultCode == "photoFileDamaged")
            #expect(verificationError?.resultCode == "photoFileDamaged")
            #expect(recorder.writeCount == 0)
            #expect(order?.photos == [otherPhoto])
        }
    }

    /// 驗證刪除的紀錄寫不進去時停止，SwiftData 沒有改動
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func align_刪除的紀錄寫不進去_停止且沒有寫入() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed([.fixture(id: "A9")], database: database)
            try await AlignmentTestSupport.saveSharedOrders([.fixture(id: "A1")], in: environment)
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            let recorder = OrderWriteRecordingDatabase(database)
            try await environment.object.close()

            // When
            let error = await #expect(throws: PersistenceError.self) {
                try await makeAlignment(recorder, in: environment).align(
                    to: snapshot,
                    status: makeStatus(),
                    missingPhotos: [:],
                    backupName: backupName
                )
            }

            // Then
            #expect(error?.resultCode == "removalsNotRecorded")
            #expect(recorder.writeCount == 0)
        }
    }

    /// 驗證找出差異之後 SwiftData 又被改動時停止，不以過時的差異改寫
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func align_找出差異後SwiftData被改動_停止且沒有改寫() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await AlignmentTestSupport.addSharedCategories(["服飾", "食品"], in: environment)
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            let spy = LegacyDatabaseSpy(database, afterRead: {
                await #expect(throws: Never.self) {
                    try await database.write { context throws(PersistenceError) in
                        context.insert(CategoryRecord(name: "服飾"))
                    }
                }
            })

            // When
            let error = await #expect(throws: PersistenceError.self) {
                try await makeAlignment(spy, in: environment).align(
                    to: snapshot,
                    status: makeStatus(),
                    missingPhotos: [:],
                    backupName: backupName
                )
            }

            // Then
            let catalog = await LookupService.swiftData(database: database).fetchCatalog().catalog
            #expect(error?.resultCode == "legacyLedgerChanged")
            #expect(catalog.categories == ["服飾"])
        }
    }

    /// 驗證第一次寫入失敗時，新增、更新與刪除都沒有留在 SwiftData
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func align_第一次寫入失敗_SwiftData沒有改動() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed(
                [.fixture(id: "A1", notes: "舊"), .fixture(id: "A9")],
                database: database
            )
            try await AlignmentTestSupport.saveSharedOrders(
                [.fixture(id: "A1", notes: "新"), .fixture(id: "A2")],
                in: environment
            )
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            let originalChecksum = try await AlignmentTestSupport.legacyChecksum(of: database)
            let recorder = OrderWriteRecordingDatabase(database, failingWrite: 1)

            // When
            let error = await #expect(throws: PersistenceError.self) {
                try await makeAlignment(recorder, in: environment).align(
                    to: snapshot,
                    status: makeStatus(),
                    missingPhotos: [:],
                    backupName: backupName
                )
            }

            // Then
            let checksum = try await AlignmentTestSupport.legacyChecksum(of: database)
            #expect(error?.resultCode == "saveFailed")
            #expect(checksum == originalChecksum)
        }
    }

    /// 驗證寫到第二批照片時中斷，重做時只寫還沒有照片的訂單，也不會再次刪除
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func align_寫到一半中斷後重做_只寫剩下的差異() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let orderIDs = (1_000..<1_060).map { "A\($0)" }
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed(categories: ["舊類別"], database: database)
            try await AlignmentTestSupport.saveSharedOrders(
                orderIDs.map { .fixture(id: $0, photos: [Data($0.utf8)]) },
                in: environment
            )
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            let interruptedRecorder = OrderWriteRecordingDatabase(database, failingWrite: 3)
            let recorder = OrderWriteRecordingDatabase(database)

            // When
            let error = await #expect(throws: PersistenceError.self) {
                try await makeAlignment(interruptedRecorder, in: environment).align(
                    to: snapshot,
                    status: makeStatus(),
                    missingPhotos: [:],
                    backupName: backupName
                )
            }
            let outcome = try await makeAlignment(recorder, in: environment).align(
                to: snapshot,
                status: makeStatus(),
                missingPhotos: [:],
                backupName: backupName
            )

            // Then
            let issues = try await AlignmentTestSupport.recordedIssues(in: environment)
            #expect(error?.resultCode == "saveFailed")
            #expect(
                interruptedRecorder.writes == [
                    makeWrite(inserted: orderIDs),
                    makeWrite(updated: Array(orderIDs.prefix(50))),
                ]
            )
            #expect(outcome == makeAligned(updated: 10))
            #expect(recorder.writes == [makeWrite(updated: Array(orderIDs.suffix(10)))])
            #expect(issues == [makeRemoval(entity: "category", reference: "#1")])
            try await expectEqualChecksums(database, snapshot, in: environment)
        }
    }

    /// 驗證合併後的新訂單與標記為已合併的來源訂單在同一次寫入，之後才寫照片
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func align_合併過的訂單_新舊兩邊在同一次寫入() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let sourceOrders: [LedgerOrder] = [.fixture(id: "A1"), .fixture(id: "A2")]
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed(sourceOrders, database: database)
            try await AlignmentTestSupport.saveSharedOrders(sourceOrders, in: environment)
            let sharedOrders = SharedOrderTestAccess(environment: environment, makeUUID: { UUID() })
            try await sharedOrders.service.mergeOrders(
                .fixture(id: "M1", photos: [firstPhoto], mergedSourceIDs: ["A1", "A2"]),
                sourceOrders
            )
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            let recorder = OrderWriteRecordingDatabase(database)

            // When
            let outcome = try await makeAlignment(recorder, in: environment).align(
                to: snapshot,
                status: makeStatus(),
                missingPhotos: [:],
                backupName: backupName
            )

            // Then
            #expect(outcome == makeAligned(inserted: 1, updated: 2))
            #expect(
                recorder.writes == [
                    makeWrite(inserted: ["M1"], updated: ["A1", "A2"]),
                    makeWrite(updated: ["M1"]),
                ]
            )
            try await expectEqualChecksums(database, snapshot, in: environment)
        }
    }

    /// 驗證 1,000 筆訂單的照片每次寫入最多 50 筆，每一筆都是自己的照片
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func align_一千筆訂單的照片不同_每次最多寫入50筆() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let orderIDs = (1_000..<2_000).map { "A\($0)" }
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed(
                orderIDs.map { .fixture(id: $0) },
                database: database
            )
            try await AlignmentTestSupport.saveSharedOrders(
                orderIDs.map { .fixture(id: $0, photos: [Data($0.utf8)]) },
                in: environment
            )
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            let recorder = OrderWriteRecordingDatabase(database)

            // When
            let outcome = try await makeAlignment(recorder, in: environment).align(
                to: snapshot,
                status: makeStatus(),
                missingPhotos: [:],
                backupName: backupName
            )

            // Then
            let updatedOrderIDs = recorder.writes.map(\.updatedOrderIDs)
            #expect(outcome == makeAligned(updated: 1_000))
            #expect(updatedOrderIDs.map(\.count) == Array(repeating: 50, count: 20))
            #expect(updatedOrderIDs.flatMap(\.self) == orderIDs)
            try await expectEqualChecksums(database, snapshot, in: environment)
        }
    }
}

// MARK: - Private Method

private extension ReverseAlignmentTests {

    /// 建立對齊的元件
    ///
    /// - Parameters:
    ///   - database: 要更新的 SwiftData 帳本
    ///   - environment: 共用物件
    /// - Returns: 對齊的元件
    func makeAlignment(
        _ database: any BuyLedgerDatabaseProtocol,
        in environment: KotlinReference<SharedEnvironment>
    ) -> ReverseAlignment {
        ReverseAlignment(
            inspector: KotlinReference(environment.object.ledgerInspector()),

            journal: KotlinReference(environment.object.landingJournal()),
            database: database
        )
    }

    /// 建立共用資料庫的遷移狀態
    ///
    /// - Parameter importCompletedAt: 匯入完成的時間，沒有完成時為 `nil`
    /// - Returns: 遷移狀態，其他欄位都沒有紀錄
    func makeStatus(
        importCompletedAt: EpochMilliseconds? = EpochMilliseconds(1_700_000_000_000)
    ) -> SharedLedgerStatus {
        SharedLedgerStatus(
            importCompletedAt: importCompletedAt,
            lastImportOutcome: nil,
            consecutiveImportFailures: 0,
            switchedAt: nil,
            landedAt: nil,
            recordCounts: [:],
            issues: []
        )
    }

    /// 建立預期的對齊結果
    ///
    /// - Parameters:
    ///   - inserted: 新增的筆數
    ///   - updated: 更新的筆數
    ///   - removed: 刪除的筆數
    /// - Returns: 對齊完成的結果
    func makeAligned(
        inserted: Int = 0,
        updated: Int = 0,
        removed: Int = 0
    ) -> ReverseAlignment.Outcome {
        .aligned(
            ReverseAlignment.Counts(
                insertedCount: inserted,
                updatedCount: updated,
                removedCount: removed
            )
        )
    }

    /// 建立預期的一次寫入
    ///
    /// - Parameters:
    ///   - inserted: 新增的訂單
    ///   - updated: 更新的訂單
    /// - Returns: 沒有刪除訂單的一次寫入
    func makeWrite(
        inserted: [String] = [],
        updated: [String] = []
    ) -> OrderWriteRecordingDatabase.Write {
        OrderWriteRecordingDatabase.Write(
            insertedOrderIDs: inserted,
            updatedOrderIDs: updated,
            deletedOrderIDs: []
        )
    }

    /// 建立預期的刪除紀錄
    ///
    /// - Parameters:
    ///   - entity: 紀錄種類
    ///   - reference: 訂單或開團的編號，其他種類是位置
    /// - Returns: 刪除的紀錄
    func makeRemoval(
        entity: String,
        reference: String
    ) -> MigrationIssue {
        MigrationIssue(
            code: "alignmentRemoved",
            entity: entity,
            reference: reference,
            detail: backupName
        )
    }

    /// 檢查讀過照片內容之後，兩邊的 checksum 相同
    ///
    /// - Parameters:
    ///   - database: SwiftData 的帳本
    ///   - snapshot: 共用資料庫的快照
    ///   - environment: 共用物件
    /// - Throws: 讀取任何一邊失敗時丟出錯誤
    func expectEqualChecksums(
        _ database: BuyLedgerDatabase,
        _ snapshot: KotlinReference<SharedData.LedgerSnapshot>,
        in environment: KotlinReference<SharedEnvironment>
    ) async throws {
        let sharedChecksum = try await AlignmentTestSupport.sharedChecksum(
            of: snapshot,
            in: environment
        )
        let legacyChecksum = try await AlignmentTestSupport.legacyChecksum(of: database)
        #expect(sharedChecksum == legacyChecksum)
    }

    /// 在 SwiftData 寫入每一種和共用資料庫不同的紀錄
    ///
    /// - Parameter database: 要寫入的 SwiftData 帳本
    /// - Throws: 寫入失敗時丟出 `PersistenceError`
    func seedOutdatedRecords(in database: BuyLedgerDatabase) async throws {
        try await database.write { context throws(PersistenceError) in
            context.insert(PaymentMethodRecord(name: "信用卡"))
            context.insert(PaymentMethodRecord(name: "轉帳", isBankTransfer: true))
            context.insert(OrderSourceRecord(name: "蝦皮"))
            context.insert(ReconciliationStatusRecord(name: "待對帳"))
            context.insert(
                FeeItemRecord(
                    name: "平台費",
                    calculation: "fixedAmount",
                    rateBase: "chargedAmount",
                    rounding: "unrounded",
                    defaultValue: 30,
                    appliesToNewOrders: false
                )
            )
            context.insert(CampaignRecord(campaign: .fixture(id: "C1", name: "舊名稱")))
            context.insert(CampaignRecord(campaign: .fixture(id: "C3", name: "三月團")))
            for reminderTimestamp in [1_775_433_600.0, 1_775_520_000.0] {
                context.insert(
                    CampaignReminderRecord(
                        campaignID: "C1",
                        eventIdentifier: "E1",
                        reminderTimestamp: Date(timeIntervalSince1970: reminderTimestamp)
                    )
                )
            }
            context.insert(
                OrderRecord(
                    order: OrderServiceTestSupport.makeFullFieldOrder(
                        id: "A1",
                        variant: .original,
                        photos: [firstPhoto]
                    )
                )
            )
        }
    }

    /// 在共用資料庫寫入每一種紀錄
    ///
    /// - Parameter environment: 共用物件
    /// - Throws: 任何一筆寫入失敗時丟出錯誤
    func saveSharedRecords(in environment: KotlinReference<SharedEnvironment>) async throws {
        try await AlignmentTestSupport.addSharedCategories(["美妝"], in: environment)
        try await AlignmentTestSupport.writeSharedLookup {
            try await environment.object.lookupLedger().addItem(
                kind: .PAYMENT_METHOD,
                name: "信用卡",
                isCardless: true,
                isBankTransfer: false
            )
        }
        try await AlignmentTestSupport.writeSharedLookup {
            try await environment.object.lookupLedger().addItem(
                kind: .RECONCILIATION_STATUS,
                name: "已對帳",
                isCardless: false,
                isBankTransfer: false
            )
        }
        for name in ["平台費", "刷卡費"] {
            try await AlignmentTestSupport.writeSharedLookup {
                try await environment.object.lookupLedger().addFeeItem(
                    feeItem: SharedData.RawFeeItem(
                        name: name,
                        calculation: "rate",
                        rateBase: "foreignCardPayment",
                        rounding: "roundUp",
                        defaultValue: "0.015",
                        appliesToNewOrders: true
                    )
                )
            }
        }
        try await AlignmentTestSupport.writeSharedLookup {
            try await environment.object.lookupLedger().addItem(
                kind: .ORDER_SOURCE,
                name: "蝦皮",
                isCardless: false,
                isBankTransfer: false
            )
        }
        try await AlignmentTestSupport.writeSharedLookup {
            try await environment.object.lookupLedger().updateOrderSource(
                base: SharedData.RawOrderSource(
                    name: "蝦皮",
                    fees: [],
                    acceptedPaymentMethods: []
                ),
                edited: SharedData.RawOrderSource(
                    name: "蝦皮",
                    fees: [SharedData.RawFeeValue(feeItemName: "平台費", value: "0.05")],
                    acceptedPaymentMethods: [
                        SharedData.RawAcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [SharedData.RawFeeValue(feeItemName: "刷卡費", value: "0.02")]
                        ),
                    ]
                ),
                onCollision: .REFUSE
            )
        }

        let campaigns = SharedCampaignTestAccess(environment: environment).service
        try await campaigns.saveCampaign(
            .fixture(
                id: "C1",
                name: "四月團",
                closeDate: Date(timeIntervalSince1970: 1_775_606_400),
                status: .closed,
                settledDate: Date(timeIntervalSince1970: 1_775_692_800),
                notes: "已結團"
            )
        )
        try await campaigns.saveCampaign(.fixture(id: "C2", name: "五月團"))
        try await campaigns.saveReminderLink(
            "C1",
            CampaignReminderLink(
                eventIdentifier: "E1",
                reminderTimestamp: Date(timeIntervalSince1970: 1_775_520_000)
            )
        )
        try await AlignmentTestSupport.saveSharedOrders(
            [
                OrderServiceTestSupport.makeFullFieldOrder(
                    id: "A1",
                    variant: .updated,
                    photos: [firstPhoto]
                ),
            ],
            in: environment
        )
    }
}
