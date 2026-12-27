//
//  MigrationStateStoreReadTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import Testing

@testable import BuyLedger

/// `MigrationStateStore` 讀取狀態檔的單元測試
struct MigrationStateStoreReadTests {

    // MARK: - Properties

    /// 不能當成狀態檔使用的內容
    private static let unreadableContents = [
        "not json",
        "[]",
        #"{"primaryStore": "shared", "everSharedPrimary": true}"#,
        #"{"schemaVersion": 0, "primaryStore": "shared", "everSharedPrimary": true}"#,
        #"{"schemaVersion": 1, "primaryStore": "other", "everSharedPrimary": true}"#,
        #"{"schemaVersion": 1, "primaryStore": "shared", "everSharedPrimary": 1}"#,
        """
        {"schemaVersion": 1, "primaryStore": "swiftData", "everSharedPrimary": false,
        "pendingMoveAside": 5}
        """,
        """
        {"schemaVersion": 1, "primaryStore": "swiftData", "everSharedPrimary": false,
        "switchedAt": "yesterday"}
        """,
        """
        {"schemaVersion": 1, "primaryStore": "swiftData", "everSharedPrimary": false,
        "landedAt": true}
        """,
        """
        {"schemaVersion": 1, "primaryStore": "swiftData", "everSharedPrimary": false,
        "unfinishedImportCount": "2"}
        """,
        """
        {"schemaVersion": 1, "primaryStore": "swiftData", "everSharedPrimary": false,
        "lastSwitchAttemptSourceChecksum": 7}
        """,
        """
        {"schemaVersion": 1, "primaryStore": "shared", "everSharedPrimary": true,
        "writeBackStoppedAt": "today"}
        """
    ]

    /// 驗證沒有狀態檔時回報尚未建立
    ///
    /// - Throws: 暫存目錄建立失敗時丟出錯誤
    @Test
    func access_沒有狀態檔_尚未建立() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }

        // When
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // Then
        #expect(store.access == .notEstablished)
    }

    /// 驗證讀不懂的內容等同沒有狀態檔
    ///
    /// - Parameter content: 狀態檔的內容
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test(arguments: MigrationStateStoreReadTests.unreadableContents)
    func access_讀不懂的內容_尚未建立(content: String) throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        try Data(content.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )

        // When
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // Then
        #expect(store.access == .notEstablished)
    }

    /// 驗證每個欄位都依檔案的鍵名讀出
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func access_欄位齊全的狀態檔_讀出每個欄位() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let content = """
            {"schemaVersion": 1, "primaryStore": "swiftData", "writerBuild": "100",
            "everSharedPrimary": true, "pendingMoveAside": "moved", "switchedAt": 1000,
            "landedAt": 2000, "writeBackStoppedAt": 3000, "legacyStoreRetiredAt": 4000,
            "legacyDataThrough": 2500, "unfinishedImportCount": 2,
            "lastSwitchAttemptSourceChecksum": "abc"}
            """
        try Data(content.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )

        // When
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // Then
        let expected = MigrationState(
            primaryStore: .swiftData,
            writerBuild: "100",
            hasUnlandedSharedData: true,
            pendingMoveAsideDirectoryName: "moved",
            switchedAt: EpochMilliseconds(1_000),
            landedAt: EpochMilliseconds(2_000),
            retirement: LegacyStoreRetirement(
                writeBackStoppedAt: EpochMilliseconds(3_000),
                retiredAt: EpochMilliseconds(4_000),
                dataThrough: EpochMilliseconds(2_500)
            ),
            unfinishedImportCount: 2,
            lastSwitchAttemptSourceChecksum: "abc"
        )
        #expect(store.access == .established(expected))
    }

    /// 驗證三個退役的時間少了任何一個時當成沒有退役，之後才會重新記下
    ///
    /// - Parameter fields: 狀態檔有的退役欄位
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test(arguments: [
        #""legacyStoreRetiredAt": 4000, "legacyDataThrough": 2500"#,
        #""writeBackStoppedAt": 3000, "legacyDataThrough": 2500"#,
        #""writeBackStoppedAt": 3000, "legacyStoreRetiredAt": 4000"#,
    ])
    func access_退役的時間不完整_當成沒有退役(fields: String) throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let content = """
            {"schemaVersion": 1, "primaryStore": "shared", "writerBuild": "100",
            "everSharedPrimary": true, "switchedAt": 1000, \(fields)}
            """
        try Data(content.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )

        // When
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // Then
        let expected = MigrationState(
            primaryStore: .shared,
            writerBuild: "100",
            hasUnlandedSharedData: true,
            switchedAt: EpochMilliseconds(1_000)
        )
        #expect(store.access == .established(expected))
    }

    /// 驗證缺少寫入者版號時當成空字串
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func access_缺少writerBuild_視為空字串() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let content = """
            {"schemaVersion": 1, "primaryStore": "swiftData", "everSharedPrimary": false}
            """
        try Data(content.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )

        // When
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // Then
        let expected = MigrationState(
            primaryStore: .swiftData,
            writerBuild: "",
            hasUnlandedSharedData: false
        )
        #expect(store.access == .established(expected))
    }

    /// 驗證有未寫回資料又沒有進行中的移開時，以共用資料庫為主，且不改寫檔案
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func access_未寫回資料卻記為SwiftData為主_以共用資料庫為主() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        let original = Data(
            """
            {"schemaVersion": 1, "primaryStore": "swiftData", "writerBuild": "100",
            "everSharedPrimary": true}
            """.utf8
        )
        try original.write(to: fileURL)

        // When
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // Then
        let expected = MigrationState(
            primaryStore: .shared,
            writerBuild: "100",
            hasUnlandedSharedData: true
        )
        #expect(store.access == .established(expected))
        #expect(try Data(contentsOf: fileURL) == original)
    }

    /// 驗證以共用資料庫為主時，一律當成有未寫回的資料
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func access_共用資料庫為主卻記為沒有未寫回資料_視為有未寫回資料() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let content = """
            {"schemaVersion": 1, "primaryStore": "shared", "writerBuild": "100",
            "everSharedPrimary": false}
            """
        try Data(content.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )

        // When
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // Then
        let expected = MigrationState(
            primaryStore: .shared,
            writerBuild: "100",
            hasUnlandedSharedData: true
        )
        #expect(store.access == .established(expected))
    }

    /// 驗證較新的格式版本只回報版本，不理會其他欄位
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func access_較新的格式版本_回報版本() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        try Data(#"{"schemaVersion": 2, "primaryStore": "other"}"#.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )

        // When
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // Then
        #expect(store.access == .newerSchema(version: 2))
    }

    /// 驗證狀態檔存在但讀不到時，和沒有狀態檔分開回報
    ///
    /// - Throws: 暫存目錄建立失敗時丟出錯誤
    @Test
    func access_狀態檔讀不到_回報讀不到() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        try MigrationStateStoreTestSupport.makeStateFileUnreadable(in: directory)

        // When
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // Then
        #expect(store.access == .unreadable)
    }

    /// 驗證原本讀不到的狀態檔可以讀取之後，重新讀取得到內容
    ///
    /// - Throws: 暫存目錄建立、刪除或寫檔失敗時丟出錯誤
    @Test
    func reloadIfUnreadable_狀態檔可以讀取之後_讀出內容() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        try MigrationStateStoreTestSupport.makeStateFileUnreadable(in: directory)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)
        try FileManager.default.removeItem(at: fileURL)
        try Data(MigrationStateStoreTestSupport.swiftDataStateJSON.utf8).write(to: fileURL)

        // When
        try store.reloadIfUnreadable()

        // Then
        let expected = MigrationState(
            primaryStore: .swiftData,
            writerBuild: "100",
            hasUnlandedSharedData: false
        )
        #expect(store.access == .established(expected))
    }

    /// 驗證狀態檔仍然讀不到時丟出讀取失敗
    ///
    /// - Throws: 暫存目錄建立失敗時丟出錯誤
    @Test
    func reloadIfUnreadable_仍然讀不到_丟出readFailed() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        try MigrationStateStoreTestSupport.makeStateFileUnreadable(in: directory)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        let error = #expect(throws: MigrationStateError.self) {
            try store.reloadIfUnreadable()
        }

        // Then
        guard case .readFailed? = error else {
            Issue.record("預期讀取失敗，實際是 \(String(describing: error))")
            return
        }

        #expect(store.access == .unreadable)
    }
}
