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
            switchedAt: EpochMilliseconds(3_000),
            retirement: LegacyStoreRetirement(
                stoppedAt: EpochMilliseconds(3_000),
                dataThrough: EpochMilliseconds(3_000)
            )
        )
        let reloaded = MigrationStateStoreTestSupport.makeStore(in: directory)
        #expect(store.access == .established(expected))
        #expect(reloaded.access == .established(expected))
    }

    /// 驗證切換和退役在同一次寫檔記下，中斷時不會只有其中一個；資料的截止時間可以比切換早
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func recordSwitch_資料截至較早的時間_一次寫檔記下切換與退役() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        try Data(MigrationStateStoreTestSupport.swiftDataStateJSON.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )
        let writeCount = Mutex(0)
        let store = MigrationStateStore(directory: directory, writerBuild: "200") { data, url in
            writeCount.withLock { $0 += 1 }
            try data.write(to: url, options: .atomic)
        }

        // When
        try store.recordSwitch(
            at: EpochMilliseconds(3_000),
            legacyDataThrough: EpochMilliseconds(2_000)
        )

        // Then
        let expected = MigrationState(
            primaryStore: .shared,
            writerBuild: "200",
            hasUnlandedSharedData: true,
            switchedAt: EpochMilliseconds(3_000),
            retirement: LegacyStoreRetirement(
                writeBackStoppedAt: EpochMilliseconds(3_000),
                retiredAt: EpochMilliseconds(3_000),
                dataThrough: EpochMilliseconds(2_000)
            )
        )
        let reloaded = MigrationStateStoreTestSupport.makeStore(in: directory)
        #expect(reloaded.access == .established(expected))
        #expect(writeCount.withLock { $0 } == 1)
    }

    // spectra-scenario: primary-store-switch / A new installation
    /// 驗證裝置上沒有 SwiftData 時只記切換，不記退役，之後不會提供再匯入一次
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func recordSwitch_沒有SwiftData_不記退役() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)
        try store.establish(from: .missing)

        // When
        try store.recordSwitch(at: EpochMilliseconds(3_000), legacyDataThrough: nil)

        // Then
        let expected = MigrationState(
            primaryStore: .shared,
            writerBuild: "200",
            hasUnlandedSharedData: true,
            switchedAt: EpochMilliseconds(3_000)
        )
        let reloaded = MigrationStateStoreTestSupport.makeStore(in: directory)
        #expect(reloaded.access == .established(expected))
    }

    /// 驗證已經退役的裝置再記一次切換時，停止寫回的時間與資料截止的時間都不會變晚
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func recordSwitch_已經退役_停止寫回的時間不變() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)
        try store.establish(from: .missing)
        try store.recordSwitch(at: EpochMilliseconds(3_000))

        // When
        try store.recordSwitch(at: EpochMilliseconds(9_000))

        // Then
        let expected = LegacyStoreRetirement(
            writeBackStoppedAt: EpochMilliseconds(3_000),
            retiredAt: EpochMilliseconds(9_000),
            dataThrough: EpochMilliseconds(3_000)
        )
        guard case .established(let state) = store.access else {
            Issue.record("預期狀態檔讀得出來，實際是 \(store.access)")
            return
        }
        #expect(state.switchedAt == EpochMilliseconds(9_000))
        #expect(state.retirement == expected)
    }

    /// 驗證記錄退役時只改變三個時間，相同的紀錄不再寫檔
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func recordRetirement_已經切換_只改變退役的時間且相同時不寫檔() throws {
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
        let retirement = LegacyStoreRetirement(
            stoppedAt: EpochMilliseconds(5_000),
            dataThrough: EpochMilliseconds(4_000)
        )

        // When
        try store.recordRetirement(retirement)
        try store.recordRetirement(retirement)

        // Then
        let expected = MigrationState(
            primaryStore: .shared,
            writerBuild: "200",
            hasUnlandedSharedData: true,
            switchedAt: EpochMilliseconds(1_000),
            retirement: retirement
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
        let store = makeStoreWithFailingSynchronization(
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

    /// 驗證確認繼續時讀不到的狀態檔已經不在，直接寫出新的狀態檔，沒有保留的檔案
    ///
    /// - Throws: 暫存目錄建立、寫檔或刪檔失敗時丟出錯誤
    @Test
    func replaceUnusableState_讀不到的原檔已經不在_寫出新的狀態檔() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        try MigrationStateStoreTestSupport.makeStateFileUnreadable(in: directory)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)
        let originalAccess = store.access
        try FileManager.default.removeItem(
            at: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )

        // When
        try store.replaceUnusableState(movingAsideTo: "moved", retainingFileAs: "retained")

        // Then
        let retainedURL = directory.appending(path: "retained")
        let reloaded = MigrationStateStoreTestSupport.makeStore(in: directory)
        #expect(originalAccess == .unreadable)
        #expect(store.access == .established(movingAsideState))
        #expect(reloaded.access == .established(movingAsideState))
        #expect(!FileManager.default.fileExists(atPath: retainedURL.path))
    }

    /// 驗證換上新的狀態檔之後存不進儲存裝置又換不回來時視為讀不到，再讀一次以檔案實際的內容為準
    ///
    /// - Throws: 暫存目錄建立、讀檔或改變權限失敗時丟出錯誤
    @Test
    func replaceUnusableState_存不進儲存裝置又換不回來_以檔案實際的內容為準() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        try MigrationStateStoreTestSupport.makeStateFileUnreadable(in: directory)
        let store = MigrationStateStore(
            directory: directory,
            writerBuild: "200",
            synchronize: { url in
                guard url.lastPathComponent == directory.lastPathComponent else {
                    return
                }
                // 目錄不能寫入時，兩個檔案不能再交換名稱
                try MigrationStateStoreTestSupport.setPermissions(0o500, at: directory)
                throw MigrationStateStoreTestSupport.WriteFailure()
            }
        )

        // When
        let error = #expect(throws: MigrationStateError.self) {
            try store.replaceUnusableState(movingAsideTo: "moved", retainingFileAs: "retained")
        }
        try MigrationStateStoreTestSupport.setPermissions(0o700, at: directory)

        // Then
        guard case .outcomeUnknown? = error else {
            Issue.record("預期不能確定結果，實際是 \(String(describing: error))")
            return
        }

        let reloaded = MigrationStateStoreTestSupport.makeStore(in: directory)
        #expect(store.access == .unreadable)
        #expect(reloaded.access == .established(movingAsideState))
    }

    /// 驗證記錄切換時清除之前沒有結束的次數，下次改回以 SwiftData 為主時才會自動匯入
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
            switchedAt: EpochMilliseconds(3_000),
            retirement: LegacyStoreRetirement(
                stoppedAt: EpochMilliseconds(3_000),
                dataThrough: EpochMilliseconds(3_000)
            )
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
        let store = makeStoreWithFailingRestoration(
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
            switchedAt: EpochMilliseconds(3_000),
            retirement: LegacyStoreRetirement(
                stoppedAt: EpochMilliseconds(3_000),
                dataThrough: EpochMilliseconds(3_000)
            )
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
        let store = makeStoreWithFailingRestoration(
            in: directory,
            writeLimit: 1
        )
        #expect(throws: MigrationStateError.self) {
            try store.recordSwitch(at: EpochMilliseconds(3_000))
        }

        // When
        let laterError = #expect(throws: MigrationStateError.self) {
            try store.recordImportStart()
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
    func recordMismatch_之後切換成功_讀回checksum而切換後移除() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        try Data(MigrationStateStoreTestSupport.swiftDataStateJSON.utf8).write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.recordMismatch(legacyChecksum: "abc")
        let attempted = MigrationStateStoreTestSupport.makeStore(in: directory).access
        try store.recordSwitch(at: EpochMilliseconds(3_000))

        // Then
        let expected = MigrationState(
            primaryStore: .swiftData,
            writerBuild: "200",
            hasUnlandedSharedData: false,
            lastMismatchedLegacyChecksum: "abc"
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
        let store = makeStoreWithFailingSynchronization(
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

    /// 驗證使用者確認移開時一次記下目錄，並改回以 SwiftData 為主，不寫入改回的時間
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func beginMoveAside_使用者確認_記下目錄並改回SwiftData() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        try Data(MigrationStateStoreTestSupport.sharedStateJSON.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.beginMoveAside(to: "moved", isConfirmed: true)

        // Then
        let expected = MigrationState(
            primaryStore: .swiftData,
            writerBuild: "200",
            hasUnlandedSharedData: true,
            pendingMoveAsideDirectoryName: "moved",
            switchedAt: EpochMilliseconds(1_000)
        )
        #expect(store.access == .established(expected))
    }

    /// 驗證由以共用資料庫為主改回時，之前的版本留下的次數歸零；原本就以 SwiftData 為主時保留匯入的次數
    ///
    /// - Parameter scenario: 原本的主要來源、有沒有還沒寫回的資料，與移開之後的次數
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test(
        "移開時只清除之前的版本留下的次數",
        arguments: [
            (primaryStore: "shared", hasUnlandedData: true, expectedCount: 0),
            ("swiftData", false, 5),
        ]
    )
    func beginMoveAside_有沒有結束的次數_改回時才清除(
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
        try store.beginMoveAside(to: "moved", isConfirmed: true)

        // Then
        guard case .established(let state) = store.access else {
            Issue.record("預期已建立狀態")
            return
        }

        #expect(state.unfinishedImportCount == scenario.expectedCount)
    }

    /// 驗證移開時保留原本改回以 SwiftData 為主的時間
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func beginMoveAside_之前改回過_保留改回的時間() throws {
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
        try store.beginMoveAside(to: "moved", isConfirmed: false)

        // Then
        guard case .established(let state) = store.access else {
            Issue.record("預期已建立狀態")
            return
        }

        #expect(state.landedAt == EpochMilliseconds(2_000))
    }

    /// 驗證移開時保留退役的紀錄而且仍然有效，之後的啟動才不會自動匯入已經過期的 SwiftData
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func beginMoveAside_已經退役_保留退役的紀錄() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let content = """
            {"schemaVersion": 1, "primaryStore": "shared", "writerBuild": "100",
            "everSharedPrimary": true, "switchedAt": 1000, "writeBackStoppedAt": 1500,
            "legacyStoreRetiredAt": 1500, "legacyDataThrough": 1200}
            """
        try Data(content.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.beginMoveAside(to: "moved", isConfirmed: true)

        // Then
        let expected = LegacyStoreRetirement(
            writeBackStoppedAt: EpochMilliseconds(1_500),
            retiredAt: EpochMilliseconds(1_500),
            dataThrough: EpochMilliseconds(1_200)
        )
        guard case .established(let state) = store.access else {
            Issue.record("預期已建立狀態")
            return
        }

        #expect(state.pendingMoveAsideDirectoryName == "moved")
        #expect(state.retirement == expected)
        #expect(state.isLegacyStoreRetired)
    }

    /// 驗證以共用資料庫為主而使用者沒有確認時不排定移開，使用者目前的資料才不會被移走
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func beginMoveAside_共用資料庫為主而沒有確認_拒絕且不改寫檔案() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        let original = Data(MigrationStateStoreTestSupport.sharedStateJSON.utf8)
        try original.write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        let error = #expect(throws: MigrationStateError.self) {
            try store.beginMoveAside(to: "moved", isConfirmed: false)
        }

        // Then
        guard case .sharedLedgerIsPrimary? = error else {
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
        WriteOperation.recordImportStart,
        WriteOperation.clearUnfinishedImports,
        WriteOperation.recordSwitch,
        WriteOperation.recordMismatch,
        WriteOperation.recordRetirement,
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

        /// 計入一次還沒結束的匯入
        case recordImportStart

        /// 清除沒有結束的匯入次數
        case clearUnfinishedImports

        /// 記錄切換
        case recordSwitch

        /// 記下中止的切換
        case recordMismatch

        /// 記錄退役
        case recordRetirement

        /// 開始移開
        case beginMoveAside

        /// 完成移開
        case finishMoveAside

        /// 計入一次沒有做完準備的啟動
        case recordUnfinishedLaunch

        /// 刪除寫回的序號
        case removeWriteBackRecord

        /// 對儲存執行這個操作
        ///
        /// - Parameter store: 要操作的儲存
        /// - Throws: 操作失敗時丟出 `MigrationStateError`
        func apply(to store: MigrationStateStore) throws(MigrationStateError) {
            switch self {
            case .establish:
                try store.establish(from: .missing)

            case .recordImportStart:
                try store.recordImportStart()

            case .clearUnfinishedImports:
                try store.clearUnfinishedImports()

            case .recordSwitch:
                try store.recordSwitch(at: EpochMilliseconds(3_000))

            case .recordMismatch:
                try store.recordMismatch(legacyChecksum: "abc")

            case .recordRetirement:
                try store.recordRetirement(
                    LegacyStoreRetirement(
                        stoppedAt: EpochMilliseconds(3_000),
                        dataThrough: EpochMilliseconds(3_000)
                    )
                )

            case .beginMoveAside:
                try store.beginMoveAside(to: "moved", isConfirmed: false)

            case .finishMoveAside:
                try store.finishMoveAside()

            case .recordUnfinishedLaunch:
                try store.recordUnfinishedLaunch()

            case .removeWriteBackRecord:
                try store.removeWriteBackRecord()
            }
        }
    }
}

// MARK: - Computed Properties

private extension MigrationStateStoreUpdateTests {

    /// 讀不到狀態檔時確認繼續，記下要移開共用資料庫的狀態
    var movingAsideState: MigrationState {
        MigrationState(
            primaryStore: .swiftData,
            writerBuild: "200",
            hasUnlandedSharedData: true,
            pendingMoveAsideDirectoryName: "moved"
        )
    }
}

// MARK: - Private Method

private extension MigrationStateStoreUpdateTests {

    /// 建立寫檔成功、但沒辦法確實存到儲存裝置的儲存
    ///
    /// - Parameter directory: 放狀態檔與序號檔的目錄
    /// - Returns: 讀取過該目錄的儲存
    func makeStoreWithFailingSynchronization(in directory: URL) -> MigrationStateStore {
        MigrationStateStore(
            directory: directory,
            writerBuild: "200",
            synchronize: { _ in
                throw MigrationStateStoreTestSupport.WriteFailure()
            }
        )
    }

    /// 建立寫檔後沒辦法存到儲存裝置，而且最多只能寫指定次數的儲存
    ///
    /// - Parameters:
    ///   - directory: 放狀態檔與序號檔的目錄
    ///   - writeLimit: 可以寫檔的次數，之後都失敗
    /// - Returns: 讀取過該目錄的儲存
    func makeStoreWithFailingRestoration(
        in directory: URL,
        writeLimit: Int
    ) -> MigrationStateStore {
        let writeCount = Mutex(0)
        return MigrationStateStore(
            directory: directory,
            writerBuild: "200",
            writeFile: { data, url in
                let isAllowed = writeCount.withLock { count in
                    count += 1
                    return count <= writeLimit
                }
                guard isAllowed else {
                    throw MigrationStateStoreTestSupport.WriteFailure()
                }
                try data.write(to: url, options: .atomic)
            },
            synchronize: { _ in
                throw MigrationStateStoreTestSupport.WriteFailure()
            }
        )
    }
}
