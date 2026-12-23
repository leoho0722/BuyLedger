//
//  MigrationStateStoreUpdateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import Testing

@testable import BuyLedger

/// `MigrationStateStore` 改寫狀態檔的單元測試
struct MigrationStateStoreUpdateTests {

    /// 驗證以 SwiftData 為主啟動時寫入目前版號
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func recordLaunchOnSwiftData_版號不同_寫入目前版號() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        try Data(MigrationStateStoreTestSupport.swiftDataStateJSON.utf8).write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.recordLaunchOnSwiftData()

        // Then
        let object = try MigrationStateStoreTestSupport.readObject(at: fileURL)
        #expect(object["writerBuild"] as? String == "200")
    }

    /// 驗證內容沒有改變時不寫檔
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func recordLaunchOnSwiftData_版號相同_不寫檔() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let content = """
            {"schemaVersion": 1, "primaryStore": "swiftData", "writerBuild": "200",
            "everSharedPrimary": false}
            """
        try Data(content.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )
        let store = MigrationStateStoreTestSupport.makeStoreWithFailingWriter(in: directory)

        // When / Then
        #expect(throws: Never.self) {
            try store.recordLaunchOnSwiftData()
        }
    }

    /// 驗證以共用資料庫為主時不改寫狀態檔
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func recordLaunchOnSwiftData_共用資料庫為主_不改寫檔案() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        let original = Data(MigrationStateStoreTestSupport.sharedStateJSON.utf8)
        try original.write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.recordLaunchOnSwiftData()

        // Then
        #expect(try Data(contentsOf: fileURL) == original)
    }

    /// 驗證記錄切換後改為共用資料庫為主，重新建立的儲存讀得回來
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func recordSwitch_SwiftData為主_寫入共用資料庫為主() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        try Data(MigrationStateStoreTestSupport.swiftDataStateJSON.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.recordSwitch(at: EpochMilliseconds(3_000))

        // Then
        let expected = MigrationState(
            primaryStore: .shared,
            writerBuild: "200",
            hasUnlandedSharedData: true,
            switchedAt: EpochMilliseconds(3_000)
        )
        let reloaded = MigrationStateStoreTestSupport.makeStore(in: directory)
        #expect(store.access == .established(expected))
        #expect(reloaded.access == .established(expected))
    }

    // spectra-scenario: legacy-store-import / A field written by a newer build
    /// 驗證改寫時保留不認得的欄位，包含巢狀物件
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func recordSwitch_含不認得的欄位_原樣保留() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        let content = """
            {"schemaVersion": 1, "primaryStore": "swiftData", "writerBuild": "100",
            "everSharedPrimary": false, "future": {"name": "value", "list": [1, 2]}}
            """
        try Data(content.utf8).write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.recordSwitch(at: EpochMilliseconds(3_000))

        // Then
        let object = try MigrationStateStoreTestSupport.readObject(at: fileURL)
        let future = try #require(object["future"] as? NSDictionary)
        let expected: NSDictionary = ["name": "value", "list": [1, 2]]
        #expect(future == expected)
    }

    // spectra-scenario: legacy-store-import / A state write is interrupted
    /// 驗證寫檔失敗時丟出錯誤，檔案與記憶體都是原本的內容
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func recordSwitch_寫檔失敗_檔案與記憶體保持原狀() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        let original = Data(MigrationStateStoreTestSupport.swiftDataStateJSON.utf8)
        try original.write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStoreWithFailingWriter(in: directory)
        let originalAccess = store.access

        // When
        let error = #expect(throws: MigrationStateError.self) {
            try store.recordSwitch(at: EpochMilliseconds(3_000))
        }

        // Then
        guard case .writeFailed? = error else {
            Issue.record("預期寫檔失敗，實際是 \(String(describing: error))")
            return
        }

        #expect(store.access == originalAccess)
        #expect(try Data(contentsOf: fileURL) == original)
    }

    /// 驗證開始移開時一次記下目錄、寫回時間，並改回以 SwiftData 為主
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func beginMoveAside_帶寫回時間_記下目錄與時間並改回SwiftData() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        try Data(MigrationStateStoreTestSupport.sharedStateJSON.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.beginMoveAside(to: "moved", landedAt: EpochMilliseconds(2_000))

        // Then
        let expected = MigrationState(
            primaryStore: .swiftData,
            writerBuild: "200",
            hasUnlandedSharedData: true,
            pendingMoveAsideDirectoryName: "moved",
            switchedAt: EpochMilliseconds(1_000),
            landedAt: EpochMilliseconds(2_000)
        )
        #expect(store.access == .established(expected))
    }

    /// 驗證沒有給寫回時間時保留原本的值
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func beginMoveAside_沒有寫回時間_保留原本的寫回時間() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let content = """
            {"schemaVersion": 1, "primaryStore": "swiftData", "writerBuild": "100",
            "everSharedPrimary": false, "landedAt": 2000}
            """
        try Data(content.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.beginMoveAside(to: "moved", landedAt: nil)

        // Then
        guard case .established(let state) = store.access else {
            Issue.record("預期已建立狀態")
            return
        }

        #expect(state.landedAt == EpochMilliseconds(2_000))
    }

    /// 驗證移開完成時清除目錄與未寫回旗標
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func finishMoveAside_移開進行中_清除目錄與未寫回旗標() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let content = """
            {"schemaVersion": 1, "primaryStore": "swiftData", "writerBuild": "100",
            "everSharedPrimary": true, "pendingMoveAside": "moved"}
            """
        try Data(content.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.finishMoveAside()

        // Then
        let expected = MigrationState(
            primaryStore: .swiftData,
            writerBuild: "200",
            hasUnlandedSharedData: false
        )
        let reloaded = MigrationStateStoreTestSupport.makeStore(in: directory)
        #expect(reloaded.access == .established(expected))
    }

    /// 驗證沒有進行中的移開時不改寫狀態檔
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func finishMoveAside_沒有移開進行中_不改寫檔案() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        let original = Data(MigrationStateStoreTestSupport.sharedStateJSON.utf8)
        try original.write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.finishMoveAside()

        // Then
        #expect(try Data(contentsOf: fileURL) == original)
    }

    /// 驗證還沒有狀態檔時，改寫狀態的操作丟出 `notEstablished`
    ///
    /// - Parameter operation: 改寫狀態的操作
    /// - Throws: 暫存目錄建立失敗時丟出錯誤
    @Test(arguments: [
        WriteOperation.recordLaunch,
        WriteOperation.recordSwitch,
        WriteOperation.beginMoveAside,
        WriteOperation.finishMoveAside
    ])
    func update_沒有狀態檔_丟出notEstablished(operation: WriteOperation) throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        let error = #expect(throws: MigrationStateError.self) {
            try operation.apply(to: store)
        }

        // Then
        guard case .notEstablished? = error else {
            Issue.record("預期尚未建立，實際是 \(String(describing: error))")
            return
        }
    }

    /// 驗證較新版本寫入的狀態檔與序號檔都不改寫
    ///
    /// - Parameter operation: 會寫檔的操作
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test(arguments: WriteOperation.allCases)
    func update_較新的格式版本_丟出newerSchema且不寫檔(operation: WriteOperation) throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        let original = Data(#"{"schemaVersion": 2, "primaryStore": "shared"}"#.utf8)
        try original.write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        let error = #expect(throws: MigrationStateError.self) {
            try operation.apply(to: store)
        }

        // Then
        guard case .newerSchema(let version)? = error else {
            Issue.record("預期版本較新，實際是 \(String(describing: error))")
            return
        }

        #expect(version == 2)
        #expect(try Data(contentsOf: fileURL) == original)
        #expect(
            !FileManager.default.fileExists(
                atPath: MigrationStateStoreTestSupport.sequenceFileURL(in: directory)
                    .path(percentEncoded: false)
            )
        )
    }
}

// MARK: - Nested Types

extension MigrationStateStoreUpdateTests {

    /// 會寫檔的操作
    enum WriteOperation: CaseIterable, Sendable {

        /// 依共用資料庫紀錄建立狀態
        case establish

        /// 記錄以 SwiftData 為主啟動
        case recordLaunch

        /// 記錄切換
        case recordSwitch

        /// 開始移開
        case beginMoveAside

        /// 完成移開
        case finishMoveAside

        /// 記下打算寫入的序號
        case recordWriteIntent

        /// 記下已套用的序號
        case recordSecondaryApplied

        /// 對儲存執行這個操作
        ///
        /// - Parameter store: 要操作的儲存
        /// - Throws: 操作失敗時丟出 `MigrationStateError`
        func apply(to store: MigrationStateStore) throws(MigrationStateError) {
            switch self {
            case .establish:
                _ = try store.establish(from: .missing)

            case .recordLaunch:
                try store.recordLaunchOnSwiftData()

            case .recordSwitch:
                try store.recordSwitch(at: EpochMilliseconds(3_000))

            case .beginMoveAside:
                try store.beginMoveAside(to: "moved", landedAt: nil)

            case .finishMoveAside:
                try store.finishMoveAside()

            case .recordWriteIntent:
                try store.recordWriteIntent(1)

            case .recordSecondaryApplied:
                try store.recordSecondaryApplied(1)
            }
        }
    }
}
