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
        #expect(first == .dataAvailable(legacyData: .absent))
        #expect(second == .dataAvailable(legacyData: .absent))
        try directory.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The ledger database is missing but photos remain
    /// 驗證只剩照片時說明內容遺失，不建立資料庫，照片不變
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

        // When
        let result = try await launch(in: directory)

        // Then
        #expect(result?.prompt?.explanation == "DAMAGED@false")
        #expect(try Data(contentsOf: photo) == Data("photo".utf8))
        #expect(!FileManager.default.fileExists(atPath: databaseURL(in: directory).path))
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
}

// MARK: - Private Method

private extension LedgerLaunchBridgeTests {

    /// 以新的共用物件啟動一次，有結果之後關閉
    ///
    /// - Parameter directory: 放帳本與啟動紀錄的暫存目錄
    /// - Returns: 帳本可以使用，或需要使用者決定
    /// - Throws: 關閉共用物件失敗時丟出錯誤
    func launch(
        in directory: TemporaryLedgerDirectory
    ) async throws -> RecordingLaunchReadinessEmitter.Record? {
        let environment = KotlinReference(SharedLedgerTestSupport().makeEnvironment(in: directory))
        let locations = LaunchFileLocations(rootDirectory: directory.locations.rootDirectory)
        let launch = LaunchTestBench.Launch(
            procedure: LedgerLaunchProcedure(
                ledger: KotlinReference(environment.object.launchLedger()),
                recordStore: LaunchRecordStore(fileURL: locations.recordFile),
                legacyFiles: LegacyStoreFiles(rootDirectory: locations.rootDirectory),
                reportFailure: { _ in }
            )
        )
        let result = await launch.prepare()
        try await environment.object.close()
        return result
    }

    /// 共用資料庫的檔案
    ///
    /// - Parameter directory: 放帳本的暫存目錄
    /// - Returns: 檔案的位置
    func databaseURL(in directory: TemporaryLedgerDirectory) -> URL {
        directory.locations.sharedDatabaseDirectory.appending(path: "BuyLedger-shared.db")
    }
}
