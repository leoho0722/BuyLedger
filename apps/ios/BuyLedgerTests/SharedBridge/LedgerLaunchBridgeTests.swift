//
//  LedgerLaunchBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerShared
import BuyLedgerSharedData
import CryptoKit
import Foundation
import Testing

@testable import BuyLedger

/// 啟動準備使用真的共用資料庫的單元測試，確認不能使用時檔案沒有改變
@Suite(.timeLimit(.hangLimit))
struct LedgerLaunchBridgeTests {

    /// 驗證第一次安裝時建立空的帳本，再啟動一次仍是同一份
    ///
    /// - Throws: 呼叫共用物件或存取檔案失敗時丟出錯誤
    @Test("第一次安裝時建立空的帳本，再啟動一次可以開啟")
    func prepare_第一次安裝後再啟動_可以使用() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()

        // When
        let first = try await launch(in: directory)
        let second = try await launch(in: directory)

        // Then
        #expect(first == .dataAvailable)
        #expect(second == .dataAvailable)
        try directory.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The ledger database is missing but photos remain
    /// 驗證只剩照片時說明內容遺失，不建立資料庫，照片不變，舊版 App 留下的檔案標記保留
    ///
    /// - Throws: 呼叫共用物件或存取檔案失敗時丟出錯誤
    @Test("只剩照片時說明內容遺失，照片不變")
    func prepare_只剩照片_說明內容遺失() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let photo = directory.locations.photosDirectory.appending(path: "photo.jpg")
        try FileManager.default.createDirectory(
            at: directory.locations.photosDirectory,
            withIntermediateDirectories: true
        )
        try Data("photo".utf8).write(to: photo)
        let locations = LaunchFileLocations(rootDirectory: directory.locations.rootDirectory)
        let legacyFile = locations.rootDirectory.appending(path: "BuyLedger.store")
        try Data("legacy".utf8).write(to: legacyFile)

        // When
        let result = try await launch(in: directory)

        // Then
        #expect(result?.prompt?.explanation == "DAMAGED@false")
        #expect(try Data(contentsOf: photo) == Data("photo".utf8))
        #expect(!FileManager.default.fileExists(atPath: databaseURL(in: directory).path))
        #expect(LaunchRecordStore(fileURL: locations.recordFile).record.legacyFiles == .kept)
        #expect(FileManager.default.fileExists(atPath: legacyFile.path))
        try directory.remove()
    }

    // spectra-scenario: persistence-failure-recovery / A damaged ledger
    /// 驗證資料庫檔案被截斷時說明毀損，檔案不搬移也不改變
    ///
    /// - Throws: 呼叫共用物件或存取檔案失敗時丟出錯誤
    @Test("檔案被截斷時說明毀損，檔案不變")
    func prepare_檔案被截斷_說明毀損而且檔案不變() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        _ = try await launch(in: directory)
        let url = databaseURL(in: directory)
        let content = try Data(contentsOf: url)
        try content.prefix(content.count / 2).write(to: url)
        let digest = SHA256.hash(data: try Data(contentsOf: url))

        // When
        let result = try await launch(in: directory)

        // Then
        #expect(result?.prompt?.explanation == "DAMAGED@false")
        #expect(SHA256.hash(data: try Data(contentsOf: url)) == digest)
        try directory.remove()
    }

    // spectra-scenario: persistence-failure-recovery / Launching with a ledger of the previous version
    /// 驗證第 1 版的帳本在啟動時升到第 2 版，訂單與照片都不變
    ///
    /// - Throws: 呼叫共用物件或存取檔案失敗時丟出錯誤
    @Test("第 1 版的帳本升級後，訂單與照片都不變")
    func prepare_第1版的帳本_升級後訂單與照片不變() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let order = LedgerOrder.fixture(id: "A0001", photos: [Data("photo".utf8)])
        try await makeFirstVersionLedger(with: order, in: directory)
        let database = SQLiteTestDatabase(url: databaseURL(in: directory))

        // When
        let result = try await launch(in: directory)

        // Then
        let environment = KotlinReference(SharedLedgerTestSupport().makeEnvironment(in: directory))
        let opened = try await environment.object.launchLedger().openAndCheck()
        let access = SharedOrderTestAccess(environment: environment, makeUUID: { UUID() })
        #expect(result == .dataAvailable)
        #expect(opened is SharedData.LaunchLedgerResult.Usable)
        #expect(try await access.fetchOrders().map(\.id) == ["A0001"])
        #expect(try await access.fetchOrderPhotos("A0001") == order.photos)
        try await environment.object.close()
        #expect(try database.readInteger("PRAGMA user_version") == 2)
        #expect(
            try database.readInteger(
                "SELECT count(*) FROM sqlite_master WHERE name LIKE 'Migration%'"
            ) == 0
        )
        try directory.remove()
    }

    // spectra-scenario: persistence-failure-recovery / A damaged ledger of the previous version
    /// 驗證第 1 版的帳本有一頁毀損時說明毀損，不升級，檔案不變
    ///
    /// - Throws: 呼叫共用物件或存取檔案失敗時丟出錯誤
    @Test("第 1 版的帳本有一頁毀損時不升級，檔案不變")
    func prepare_第1版的帳本有一頁毀損_不升級而且檔案不變() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        try await makeFirstVersionLedger(with: .fixture(id: "A0001"), in: directory)
        let url = databaseURL(in: directory)
        let database = SQLiteTestDatabase(url: url)
        let pageSize = try database.readInteger("PRAGMA page_size")
        // 升級與開啟時的查詢都不會讀到這個資料表
        let page = try database.readInteger(
            "SELECT rootpage FROM sqlite_master WHERE name = 'OrderPhoto'"
        )
        var content = try Data(contentsOf: url)
        content.replaceSubrange(
            (page - 1) * pageSize..<page * pageSize,
            with: Data(repeating: 0x5A, count: pageSize)
        )
        try content.write(to: url)

        // When
        let result = try await launch(in: directory)

        // Then
        #expect(result?.prompt?.explanation == "DAMAGED@false")
        #expect(try Data(contentsOf: url) == content)
        #expect(try database.readInteger("PRAGMA user_version") == 1)
        try directory.remove()
    }

    // spectra-scenario: persistence-failure-recovery / Confirming the move
    /// 驗證確認移開後，資料庫檔案與照片原封不動留在移開的目錄，之後是空的帳本
    ///
    /// - Throws: 呼叫共用物件或存取檔案失敗時丟出錯誤
    @Test("移開後檔案與照片都不變")
    func resolve_確認移開_檔案與照片不變() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        _ = try await launch(in: directory)
        let url = databaseURL(in: directory)
        try Data(repeating: 1, count: 8_192).write(to: url)
        let photos = directory.locations.photosDirectory
        try FileManager.default.createDirectory(at: photos, withIntermediateDirectories: true)
        try Data("first".utf8).write(to: photos.appending(path: "1.jpg"))
        try Data("second".utf8).write(to: photos.appending(path: "2.jpg"))
        let locations = LaunchFileLocations(rootDirectory: directory.locations.rootDirectory)

        // When
        let result = try await launch(in: directory, resolving: "moveAside")

        // Then
        let moved = locations.movedAsideDirectory.appending(path: "20260430T000000000Z")
        let movedPhotos = moved.appending(path: photos.lastPathComponent)
        #expect(result == .dataAvailable)
        #expect(
            try Data(contentsOf: moved.appending(path: url.lastPathComponent))
                == Data(repeating: 1, count: 8_192)
        )
        #expect(
            try Data(contentsOf: movedPhotos.appending(path: "1.jpg")) == Data("first".utf8)
        )
        #expect(
            try Data(contentsOf: movedPhotos.appending(path: "2.jpg")) == Data("second".utf8)
        )
        #expect(FileManager.default.fileExists(atPath: url.path))
        try directory.remove()
    }
}

// MARK: - Private Method

private extension LedgerLaunchBridgeTests {

    /// 建立有一筆訂單的帳本，再改回第 1 版
    ///
    /// - Parameters:
    ///   - order: 訂單與它的照片
    ///   - directory: 放帳本的暫存目錄
    /// - Throws: 建立、寫入或關閉帳本失敗時丟出錯誤
    func makeFirstVersionLedger(
        with order: LedgerOrder,
        in directory: TemporaryLedgerDirectory
    ) async throws {
        let environment = KotlinReference(SharedLedgerTestSupport().makeEnvironment(in: directory))
        try await SharedTestLedger().createLedger(in: environment)
        try await SharedOrderTestAccess(environment: environment, makeUUID: { UUID() })
            .putOrder(order)
        try await environment.object.close()
        try SQLiteTestDatabase(url: databaseURL(in: directory)).convertToFirstVersion()
    }

    /// 以新的共用物件啟動一次，有結果之後關閉
    ///
    /// - Parameters:
    ///   - directory: 放帳本與啟動紀錄的暫存目錄
    ///   - resolutionCode: 帳本不能使用時選的處置；`nil` 時不處置
    /// - Returns: 帳本可以使用，或需要使用者決定
    /// - Throws: 關閉共用物件失敗時丟出錯誤
    func launch(
        in directory: TemporaryLedgerDirectory,
        resolving resolutionCode: String? = nil
    ) async throws -> RecordingLaunchReadinessEmitter.Record? {
        let environment = KotlinReference(SharedLedgerTestSupport().makeEnvironment(in: directory))
        let locations = LaunchFileLocations(rootDirectory: directory.locations.rootDirectory)
        let launch = LaunchTestBench.Launch(
            procedure: LedgerLaunchProcedure(
                ledger: KotlinReference(environment.object.launchLedger()),
                recordStore: LaunchRecordStore(fileURL: locations.recordFile),
                legacyFiles: LegacyStoreFiles(rootDirectory: locations.rootDirectory),
                movedAsideDirectory: locations.movedAsideDirectory,
                now: { TestEnvironment().fixedNow },
                reportFailure: { _ in }
            )
        )
        var result = await launch.prepare()
        if let resolutionCode {
            result = try await launch.resolve(resolutionCode)
        }
        try await environment.object.close()
        return result
    }

    /// 共用資料庫的檔案
    ///
    /// - Parameter directory: 放帳本的暫存目錄
    /// - Returns: 檔案的位置
    func databaseURL(in directory: TemporaryLedgerDirectory) -> URL {
        directory.locations.databaseDirectory.appending(path: "BuyLedger-shared.db")
    }
}
