//
//  MigrationStateStoreUpdateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import Synchronization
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

    /// 驗證寫回完成時在同一次寫檔改回 SwiftData 為主並記下時間，中斷時才不會只改到一部分
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func recordLanding_共用資料庫為主_一次寫檔改回SwiftData() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        try Data(MigrationStateStoreTestSupport.sharedStateJSON.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )
        let writeCount = Mutex(0)
        let store = MigrationStateStore(directory: directory, writerBuild: "200") { data, url in
            writeCount.withLock { $0 += 1 }
            try data.write(to: url, options: .atomic)
        }

        // When
        try store.recordLanding(at: EpochMilliseconds(5_000))

        // Then
        let expected = MigrationState(
            primaryStore: .swiftData,
            writerBuild: "200",
            hasUnlandedSharedData: false,
            switchedAt: EpochMilliseconds(1_000),
            landedAt: EpochMilliseconds(5_000)
        )
        let reloaded = MigrationStateStoreTestSupport.makeStore(in: directory)
        #expect(reloaded.access == .established(expected))
        #expect(writeCount.withLock { $0 } == 1)
    }

    /// 驗證還原狀態檔時也確實存到儲存裝置：第一次同步失敗後，檔案與資料夾會再各同步一次
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func recordSwitch_只有第一次同步失敗_還原的內容再同步一次() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        let original = Data(MigrationStateStoreTestSupport.swiftDataStateJSON.utf8)
        try original.write(to: fileURL)
        let synchronizedNames = Mutex<[String]>([])
        let store = MigrationStateStore(
            directory: directory,
            writerBuild: "200",
            synchronize: { url in
                let isFirst = synchronizedNames.withLock { names in
                    names.append(url.lastPathComponent)
                    return names.count == 1
                }
                if isFirst {
                    throw MigrationStateStoreTestSupport.WriteFailure()
                }
            }
        )

        // When
        #expect(throws: MigrationStateError.self) {
            try store.recordSwitch(at: EpochMilliseconds(3_000))
        }

        // Then
        #expect(try Data(contentsOf: fileURL) == original)
        #expect(
            synchronizedNames.withLock { $0 }
                == [
                    fileURL.lastPathComponent,
                    fileURL.lastPathComponent,
                    directory.lastPathComponent,
                ]
        )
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

    /// 驗證寫檔後沒辦法確實存到儲存裝置時丟出錯誤，檔案還原成原本的內容
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func recordSwitch_沒有確實存到儲存裝置_檔案與記憶體保持原狀() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        let original = Data(MigrationStateStoreTestSupport.swiftDataStateJSON.utf8)
        try original.write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStoreWithFailingSynchronization(
            in: directory
        )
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

    /// 驗證記錄切換時清除之前沒有結束的次數，否則接下來的對齊不會執行
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func recordSwitch_之前有沒結束的匯入_次數歸零() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)
        try store.establish(from: .missing)
        for _ in 1...5 {
            try store.recordImportStart()
        }

        // When
        try store.recordSwitch(at: EpochMilliseconds(3_000))

        // Then
        let expected = MigrationState(
            primaryStore: .shared,
            writerBuild: "200",
            hasUnlandedSharedData: true,
            switchedAt: EpochMilliseconds(3_000)
        )
        #expect(store.access == .established(expected))
    }

    /// 驗證寫檔後存不進儲存裝置又不能還原時視為讀不到，再讀一次以檔案實際的內容為準
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func recordSwitch_不能還原而檔案是新的內容_再讀一次以共用資料庫為主() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        try Data(MigrationStateStoreTestSupport.swiftDataStateJSON.utf8).write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStoreWithFailingRestoration(
            in: directory,
            writeLimit: 1
        )

        // When
        let error = #expect(throws: MigrationStateError.self) {
            try store.recordSwitch(at: EpochMilliseconds(3_000))
        }
        let accessAfterFailure = store.access
        try store.reloadIfUnreadable()

        // Then
        guard case .outcomeUnknown? = error else {
            Issue.record("預期不能確定內容，實際是 \(String(describing: error))")
            return
        }

        #expect(accessAfterFailure == .unreadable)
        let expected = MigrationState(
            primaryStore: .shared,
            writerBuild: "200",
            hasUnlandedSharedData: true,
            switchedAt: EpochMilliseconds(3_000)
        )
        #expect(store.access == .established(expected))
    }

    /// 驗證不能確定內容之後不再改寫；檔案其實是原本的內容時，再讀一次仍以 SwiftData 為主
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func recordSwitch_不能還原而檔案是原本的內容_再讀一次以SwiftData為主() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        let original = Data(MigrationStateStoreTestSupport.swiftDataStateJSON.utf8)
        try original.write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStoreWithFailingRestoration(
            in: directory,
            writeLimit: 1
        )
        #expect(throws: MigrationStateError.self) {
            try store.recordSwitch(at: EpochMilliseconds(3_000))
        }

        // When
        let laterError = #expect(throws: MigrationStateError.self) {
            try store.recordLaunchOnSwiftData()
        }
        try original.write(to: fileURL)
        try store.reloadIfUnreadable()

        // Then
        guard case .notEstablished? = laterError else {
            Issue.record("預期沒有可用的狀態檔，實際是 \(String(describing: laterError))")
            return
        }

        let expected = MigrationState(
            primaryStore: .swiftData,
            writerBuild: "100",
            hasUnlandedSharedData: false
        )
        #expect(store.access == .established(expected))
    }

    /// 驗證還沒做完移開時不可以切換，否則下次啟動會移開使用者的資料
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func recordSwitch_移開進行中_拒絕且不改寫檔案() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        let content = """
            {"schemaVersion": 1, "primaryStore": "swiftData", "writerBuild": "100",
            "everSharedPrimary": true, "pendingMoveAside": "moved"}
            """
        try Data(content.utf8).write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        let error = #expect(throws: MigrationStateError.self) {
            try store.recordSwitch(at: EpochMilliseconds(3_000))
        }

        // Then
        guard case .moveAsidePending? = error else {
            Issue.record("預期還沒做完移開，實際是 \(String(describing: error))")
            return
        }

        #expect(try Data(contentsOf: fileURL) == Data(content.utf8))
    }

    /// 驗證中止的切換記下來源的 checksum，切換成功後不留下
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func recordSwitchAttempt_之後切換成功_讀回checksum而切換後移除() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        try Data(MigrationStateStoreTestSupport.swiftDataStateJSON.utf8).write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.recordSwitchAttempt(sourceChecksum: "abc")
        let attempted = MigrationStateStoreTestSupport.makeStore(in: directory).access
        try store.recordSwitch(at: EpochMilliseconds(3_000))

        // Then
        let expected = MigrationState(
            primaryStore: .swiftData,
            writerBuild: "200",
            hasUnlandedSharedData: false,
            lastSwitchAttemptSourceChecksum: "abc"
        )
        #expect(attempted == .established(expected))
        let object = try MigrationStateStoreTestSupport.readObject(at: fileURL)
        #expect(object["lastSwitchAttemptSourceChecksum"] == nil)
        #expect(object["primaryStore"] as? String == "shared")
    }

    /// 驗證原本沒有狀態檔、寫檔後又沒辦法確實存到儲存裝置時，不留下寫到一半的狀態檔
    ///
    /// - Throws: 暫存目錄建立失敗時丟出錯誤
    @Test
    func establish_沒有確實存到儲存裝置_不留下狀態檔() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStoreWithFailingSynchronization(
            in: directory
        )

        // When
        #expect(throws: MigrationStateError.self) {
            try store.establish(from: .missing)
        }

        // Then
        #expect(store.access == .notEstablished)
        #expect(
            !FileManager.default.fileExists(
                atPath: MigrationStateStoreTestSupport.stateFileURL(in: directory).path
            )
        )
    }

    /// 驗證每次開始匯入都累計一次，重新建立的儲存讀得回來
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func recordImportStart_連續開始兩次_累計次數() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        try Data(MigrationStateStoreTestSupport.swiftDataStateJSON.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.recordImportStart()
        try store.recordImportStart()

        // Then
        let expected = MigrationState(
            primaryStore: .swiftData,
            writerBuild: "200",
            hasUnlandedSharedData: false,
            unfinishedImportCount: 2
        )
        let reloaded = MigrationStateStoreTestSupport.makeStore(in: directory)
        #expect(reloaded.access == .established(expected))
    }

    /// 驗證清除沒有結束的匯入次數後，狀態檔不再有這個欄位
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func clearUnfinishedImports_有沒結束的匯入_移除欄位() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        try Data(MigrationStateStoreTestSupport.swiftDataStateJSON.utf8).write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)
        try store.recordImportStart()

        // When
        try store.clearUnfinishedImports()

        // Then
        let object = try MigrationStateStoreTestSupport.readObject(at: fileURL)
        #expect(object["unfinishedImportCount"] == nil)
        #expect(object["primaryStore"] as? String == "swiftData")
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

    /// 驗證由以共用資料庫為主改回時，對齊沒有結束的次數歸零；原本就以 SwiftData 為主時保留匯入的次數
    ///
    /// - Parameter scenario: 原本的主要來源、有沒有還沒寫回的資料，與移開之後的次數
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test(
        "移開時只清除對齊的次數",
        arguments: [
            (primaryStore: "shared", hasUnlandedData: true, expectedCount: 0),
            ("swiftData", false, 5),
        ]
    )
    func beginMoveAside_有沒有結束的次數_只清除對齊的次數(
        scenario: (primaryStore: String, hasUnlandedData: Bool, expectedCount: Int)
    ) throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let content = """
            {"schemaVersion": 1, "primaryStore": "\(scenario.primaryStore)", "writerBuild": "100",
            "everSharedPrimary": \(scenario.hasUnlandedData), "switchedAt": 1000,
            "unfinishedImportCount": 5}
            """
        try Data(content.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.beginMoveAside(to: "moved", landedAt: EpochMilliseconds(2_000))

        // Then
        guard case .established(let state) = store.access else {
            Issue.record("預期已建立狀態")
            return
        }

        #expect(state.unfinishedImportCount == scenario.expectedCount)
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

    /// 驗證以共用資料庫為主時，沒有寫回時間就不排定移開，使用者目前的資料才不會被移走
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func beginMoveAside_共用資料庫為主而沒有寫回時間_拒絕且不改寫檔案() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        let original = Data(MigrationStateStoreTestSupport.sharedStateJSON.utf8)
        try original.write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        let error = #expect(throws: MigrationStateError.self) {
            try store.beginMoveAside(to: "moved", landedAt: nil)
        }

        // Then
        guard case .sharedStoreIsPrimary? = error else {
            Issue.record("預期以共用資料庫為主，實際是 \(String(describing: error))")
            return
        }

        #expect(try Data(contentsOf: fileURL) == original)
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
        WriteOperation.recordImportStart,
        WriteOperation.clearUnfinishedImports,
        WriteOperation.recordSwitch,
        WriteOperation.recordSwitchAttempt,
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

        /// 計入一次還沒結束的匯入
        case recordImportStart

        /// 清除沒有結束的匯入次數
        case clearUnfinishedImports

        /// 記錄切換
        case recordSwitch

        /// 記下中止的切換
        case recordSwitchAttempt

        /// 開始移開
        case beginMoveAside

        /// 完成移開
        case finishMoveAside

        /// 記下打算寫入的序號
        case recordWriteIntent

        /// 記下第二個資料庫的處理結果
        case recordSecondaryResult

        /// 計入一次沒有做完準備的啟動
        case recordUnfinishedLaunch

        /// 記錄資料已經寫回 SwiftData
        case recordLanding

        /// 對儲存執行這個操作
        ///
        /// - Parameter store: 要操作的儲存
        /// - Throws: 操作失敗時丟出 `MigrationStateError`
        func apply(to store: MigrationStateStore) throws(MigrationStateError) {
            switch self {
            case .establish:
                try store.establish(from: .missing)

            case .recordLaunch:
                try store.recordLaunchOnSwiftData()

            case .recordImportStart:
                try store.recordImportStart()

            case .clearUnfinishedImports:
                try store.clearUnfinishedImports()

            case .recordSwitch:
                try store.recordSwitch(at: EpochMilliseconds(3_000))

            case .recordSwitchAttempt:
                try store.recordSwitchAttempt(sourceChecksum: "abc")

            case .beginMoveAside:
                try store.beginMoveAside(to: "moved", landedAt: nil)

            case .finishMoveAside:
                try store.finishMoveAside()

            case .recordWriteIntent:
                try store.recordWriteIntent(1)

            case .recordSecondaryResult:
                try store.recordSecondaryResult(applied: 1, unresolvedMismatch: nil)

            case .recordUnfinishedLaunch:
                try store.recordUnfinishedLaunch()

            case .recordLanding:
                try store.recordLanding(at: EpochMilliseconds(4_000))
            }
        }
    }
}
