//
//  LedgerPhotoRestorerTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation
import Testing

@testable import BuyLedger

/// `LedgerPhotoRestorer` 的單元測試，使用真的共用資料庫與記憶體中的 SwiftData
struct LedgerPhotoRestorerTests {

    // MARK: - Properties

    /// 照片，SHA-256 開頭是 `0390`
    private let firstPhoto = Data([1, 2, 3])

    /// 照片，SHA-256 開頭是 `787c`
    private let secondPhoto = Data([4, 5, 6])

    /// 共用資料庫沒有引用的照片
    private let otherPhoto = Data([7, 8, 9])

    /// 驗證不見的照片檔，以及大小相同但內容毀損的照片檔都補回，兩邊的 checksum 相同
    ///
    /// - Throws: 建立資料、使用共用資料庫或讀寫照片檔失敗時丟出錯誤
    @Test
    func restorePhotos_照片檔不見與內容毀損_都補回() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let order = LedgerOrder.fixture(id: "A1", photos: [firstPhoto, secondPhoto])
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed([order], database: database)
            try await AlignmentTestSupport.saveSharedOrders([order], in: environment)
            let firstURL = AlignmentTestSupport.sharedPhotoURL(of: firstPhoto, in: environment)
            let secondURL = AlignmentTestSupport.sharedPhotoURL(of: secondPhoto, in: environment)
            try FileManager.default.removeItem(at: firstURL)
            try Data([9, 9, 9]).write(to: secondURL)
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            let spy = LegacyDatabaseSpy(database)

            // When
            let outcome = try await makeRestorer(spy, in: environment).restorePhotos(in: snapshot)

            // Then
            let issues = try await AlignmentTestSupport.recordedIssues(in: environment)
            let sharedChecksum = try await AlignmentTestSupport.sharedChecksum(
                of: snapshot,
                in: environment
            )
            let legacyChecksum = try await AlignmentTestSupport.legacyChecksum(of: database)
            #expect(outcome.restoredCount == 2)
            #expect(outcome.missingPhotos == [:])
            #expect(try Data(contentsOf: firstURL) == firstPhoto)
            #expect(try Data(contentsOf: secondURL) == secondPhoto)
            #expect(sharedChecksum == legacyChecksum)
            #expect(issues.map(\.code) == ["photoFileRestored", "photoFileRestored"])
            #expect(issues.map(\.entity) == ["order", "order"])
            #expect(issues.map(\.reference) == ["A1", "A1"])
            #expect(
                issues.map(\.detail).sorted() == [
                    "039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81",
                    "787c798e39a5bc1910355bae6d0cd87a36b2e10fd0202a83e3bb6b005da83472",
                ]
            )
            #expect(spy.writeCount == 0)
        }
    }

    /// 驗證同一筆訂單沒有這張照片時改從其他訂單找，兩筆訂單共用的照片檔只補一次
    ///
    /// - Throws: 建立資料、使用共用資料庫或讀寫照片檔失敗時丟出錯誤
    @Test
    func restorePhotos_照片只在其他訂單_從其他訂單補回一次() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed(
                [
                    .fixture(id: "A1", photos: [otherPhoto]),
                    .fixture(id: "A3", photos: [secondPhoto, firstPhoto]),
                ],
                database: database
            )
            try await AlignmentTestSupport.saveSharedOrders(
                [
                    .fixture(id: "A1", photos: [firstPhoto]),
                    .fixture(id: "A2", photos: [firstPhoto]),
                ],
                in: environment
            )
            let photoURL = AlignmentTestSupport.sharedPhotoURL(of: firstPhoto, in: environment)
            try FileManager.default.removeItem(at: photoURL)
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)

            // When
            let outcome = try await makeRestorer(database, in: environment)
                .restorePhotos(in: snapshot)

            // Then
            let issues = try await AlignmentTestSupport.recordedIssues(in: environment)
            #expect(outcome.restoredCount == 1)
            #expect(outcome.missingPhotos == [:])
            #expect(try Data(contentsOf: photoURL) == firstPhoto)
            #expect(
                issues == [
                    MigrationIssue(
                        code: "photoFileRestored",
                        entity: "order",
                        reference: "A1",
                        detail: "039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81"
                    ),
                ]
            )
        }
    }

    /// 驗證 SwiftData 也沒有的照片記下訂單編號與雜湊，其他照片照樣補回
    ///
    /// - Throws: 建立資料、使用共用資料庫或讀寫照片檔失敗時丟出錯誤
    @Test
    func restorePhotos_SwiftData也沒有_記下訂單並補回其他照片() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            try await OrderServiceTestSupport.seed(
                [
                    .fixture(id: "A1", photos: [otherPhoto]),
                    .fixture(id: "A2", photos: [secondPhoto]),
                ],
                database: database
            )
            try await AlignmentTestSupport.saveSharedOrders(
                [
                    .fixture(id: "A1", photos: [firstPhoto]),
                    .fixture(id: "A2", photos: [secondPhoto]),
                ],
                in: environment
            )
            let missingURL = AlignmentTestSupport.sharedPhotoURL(of: firstPhoto, in: environment)
            let restoredURL = AlignmentTestSupport.sharedPhotoURL(of: secondPhoto, in: environment)
            try FileManager.default.removeItem(at: missingURL)
            try FileManager.default.removeItem(at: restoredURL)
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)

            // When
            let outcome = try await makeRestorer(database, in: environment)
                .restorePhotos(in: snapshot)

            // Then
            let issues = try await AlignmentTestSupport.recordedIssues(in: environment)
            #expect(outcome.restoredCount == 1)
            #expect(
                outcome.missingPhotos == [
                    LedgerDifference.Key("A1"): [
                        "039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81",
                    ],
                ]
            )
            #expect(!FileManager.default.fileExists(atPath: missingURL.path))
            #expect(try Data(contentsOf: restoredURL) == secondPhoto)
            #expect(
                issues == [
                    MigrationIssue(
                        code: "photoFileRestored",
                        entity: "order",
                        reference: "A2",
                        detail: "787c798e39a5bc1910355bae6d0cd87a36b2e10fd0202a83e3bb6b005da83472"
                    ),
                    MigrationIssue(
                        code: "photoFileMissing",
                        entity: "order",
                        reference: "A1",
                        detail: "039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81"
                    ),
                ]
            )
        }
    }

    /// 驗證找不到的照片寫不進紀錄時失敗，不會沒有留下紀錄就繼續
    ///
    /// - Throws: 建立資料、使用共用資料庫或刪除照片檔失敗時丟出錯誤
    @Test
    func restorePhotos_找不到的照片寫不進紀錄_丟出錯誤() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            try await AlignmentTestSupport.saveSharedOrders(
                [.fixture(id: "A1", photos: [firstPhoto])],
                in: environment
            )
            try FileManager.default.removeItem(
                at: AlignmentTestSupport.sharedPhotoURL(of: firstPhoto, in: environment)
            )
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            let spy = LegacyDatabaseSpy(
                BuyLedgerDatabaseTestSupport.makeInMemoryDatabase(),
                afterRead: {
                    await #expect(throws: Never.self) {
                        try await environment.object.close()
                    }
                }
            )

            // When
            let error = await #expect(throws: PersistenceError.self) {
                try await makeRestorer(spy, in: environment).restorePhotos(in: snapshot)
            }

            // Then
            #expect(error?.resultCode == "photoFindingsNotRecorded")
        }
    }

    /// 驗證照片都正常時不讀 SwiftData，也不留下紀錄
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func restorePhotos_照片都正常_不讀取也不記錄() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let spy = LegacyDatabaseSpy(BuyLedgerDatabaseTestSupport.makeInMemoryDatabase())
            try await AlignmentTestSupport.saveSharedOrders(
                [.fixture(id: "A1", photos: [firstPhoto])],
                in: environment
            )
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)

            // When
            let outcome = try await makeRestorer(spy, in: environment).restorePhotos(in: snapshot)

            // Then
            #expect(outcome.restoredCount == 0)
            #expect(outcome.missingPhotos == [:])
            #expect(try await AlignmentTestSupport.recordedIssues(in: environment) == [])
            #expect(spy.readCount == 0)
            #expect(spy.writeCount == 0)
        }
    }

    /// 驗證沒有檢查完照片時失敗，不當成照片都正常
    ///
    /// - Throws: 建立資料或使用共用資料庫失敗時丟出錯誤
    @Test
    func restorePhotos_共用資料庫已關閉_丟出錯誤() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let spy = LegacyDatabaseSpy(BuyLedgerDatabaseTestSupport.makeInMemoryDatabase())
            try await AlignmentTestSupport.saveSharedOrders(
                [.fixture(id: "A1", photos: [firstPhoto])],
                in: environment
            )
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
            try await environment.object.close()

            // When
            let error = await #expect(throws: PersistenceError.self) {
                try await makeRestorer(spy, in: environment).restorePhotos(in: snapshot)
            }

            // Then
            #expect(error?.resultCode == "databaseUnavailable")
            #expect(spy.readCount == 0)
        }
    }
}

// MARK: - Private Method

private extension LedgerPhotoRestorerTests {

    /// 建立補照片的元件
    ///
    /// - Parameters:
    ///   - database: SwiftData 的帳本
    ///   - environment: 共用物件
    /// - Returns: 補照片的元件
    func makeRestorer(
        _ database: any BuyLedgerDatabaseProtocol,
        in environment: KotlinReference<SharedEnvironment>
    ) -> LedgerPhotoRestorer {
        LedgerPhotoRestorer(
            inspector: KotlinReference(environment.object.ledgerInspector()),
            ledger: KotlinReference(environment.object.migrationLedger()),
            database: database,
            makeUUID: { UUID() }
        )
    }
}
