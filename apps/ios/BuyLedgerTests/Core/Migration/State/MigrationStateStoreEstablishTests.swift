//
//  MigrationStateStoreEstablishTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import Testing

@testable import BuyLedger

/// `MigrationStateStore.establish(from:)` 依共用資料庫紀錄推斷狀態的單元測試
struct MigrationStateStoreEstablishTests {

    // MARK: - Properties

    /// 切換時間與寫回時間的組合，以及預期的主要來源
    private static let timeCases = [
        TimeCase(switchedAt: 100, landedAt: 50, expected: .shared),
        TimeCase(switchedAt: 100, landedAt: 100, expected: .shared),
        TimeCase(switchedAt: 100, landedAt: 101, expected: .swiftData),
        TimeCase(switchedAt: nil, landedAt: 200, expected: .swiftData),
        TimeCase(switchedAt: nil, landedAt: nil, expected: .swiftData)
    ]

    // spectra-scenario: legacy-store-import / The state file is missing after a switch
    /// 驗證切換後沒有狀態檔時，推斷為以共用資料庫為主
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func establish_切換後沒有狀態檔_以共用資料庫為主() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.establish(
            from: .readable(
                switchedAt: EpochMilliseconds(1_000),
                landedAt: nil,
                retirement: nil
            )
        )

        // Then
        let expected = MigrationState(
            primaryStore: .shared,
            writerBuild: "200",
            hasUnlandedSharedData: true,
            switchedAt: EpochMilliseconds(1_000)
        )
        #expect(store.access == .established(expected))
    }

    // spectra-scenario: legacy-store-import / The state file is missing after a landing
    /// 驗證寫回之後沒有狀態檔時，推斷為以 SwiftData 為主
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func establish_寫回後沒有狀態檔_以SwiftData為主() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.establish(
            from: .readable(
                switchedAt: EpochMilliseconds(1_000),
                landedAt: EpochMilliseconds(2_000),
                retirement: nil
            )
        )

        // Then
        let expected = MigrationState(
            primaryStore: .swiftData,
            writerBuild: "200",
            hasUnlandedSharedData: false,
            switchedAt: EpochMilliseconds(1_000),
            landedAt: EpochMilliseconds(2_000)
        )
        #expect(store.access == .established(expected))
    }

    /// 驗證切換與寫回時間的先後決定主要來源
    ///
    /// - Parameter timeCase: 兩個時間與預期的主要來源
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test(arguments: MigrationStateStoreEstablishTests.timeCases)
    func establish_讀得到移轉紀錄_依時間先後推斷主要來源(timeCase: TimeCase) throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.establish(
            from: .readable(
                switchedAt: timeCase.switchedAt.map { EpochMilliseconds($0) },
                landedAt: timeCase.landedAt.map { EpochMilliseconds($0) },
                retirement: nil
            )
        )

        // Then
        guard case .established(let state) = store.access else {
            Issue.record("預期已建立狀態")
            return
        }

        #expect(state.primaryStore == timeCase.expected)
    }

    // spectra-scenario: legacy-store-import / The state file is missing and the shared database cannot be opened
    /// 驗證共用資料庫打不開時，推斷為以共用資料庫為主
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func establish_共用資料庫打不開_以共用資料庫為主() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.establish(from: .unreadable)

        // Then
        let expected = MigrationState(
            primaryStore: .shared,
            writerBuild: "200",
            hasUnlandedSharedData: true
        )
        #expect(store.access == .established(expected))
    }

    // spectra-scenario: primary-store-switch / An inferred primary store is confirmed later
    // spectra-scenario: legacy-store-import / An inferred primary store is confirmed later
    /// 驗證推斷時打不開共用資料庫，之後讀得到它的紀錄時，依兩個時間重新推斷並寫檔
    ///
    /// - Parameter timeCase: 兩個時間與預期的主要來源
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test(arguments: MigrationStateStoreEstablishTests.timeCases)
    func establish_推斷時打不開之後讀得到_依時間重新推斷(timeCase: TimeCase) throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        try MigrationStateStoreTestSupport.makeStore(in: directory).establish(from: .unreadable)
        let store = MigrationStateStore(directory: directory, writerBuild: "201")
        let isInferenceNeeded = store.isInferenceNeeded

        // When
        try store.establish(
            from: .readable(
                switchedAt: timeCase.switchedAt.map { EpochMilliseconds($0) },
                landedAt: timeCase.landedAt.map { EpochMilliseconds($0) },
                retirement: nil
            )
        )

        // Then
        let expected = MigrationState(
            primaryStore: timeCase.expected,
            writerBuild: "201",
            hasUnlandedSharedData: timeCase.expected == .shared,
            switchedAt: timeCase.switchedAt.map { EpochMilliseconds($0) },
            landedAt: timeCase.landedAt.map { EpochMilliseconds($0) }
        )
        #expect(isInferenceNeeded)
        #expect(!store.isInferenceNeeded)
        #expect(store.access == .established(expected))
        #expect(MigrationStateStoreTestSupport.makeStore(in: directory).access == store.access)
    }

    /// 驗證記著切換時間的狀態檔不會因為共用資料庫的紀錄而改變
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func establish_記著切換時間_不重新推斷() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        let original = Data(MigrationStateStoreTestSupport.sharedStateJSON.utf8)
        try original.write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.establish(from: .readable(switchedAt: nil, landedAt: nil, retirement: nil))

        // Then
        #expect(!store.isInferenceNeeded)
        #expect(try Data(contentsOf: fileURL) == original)
    }

    /// 驗證沒有狀態檔而共用資料庫記著退役時，三個時間都寫進狀態檔，重新建立的儲存讀得回來
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func establish_共用資料庫記著退役_寫進狀態檔() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)
        let retirement = LegacyStoreRetirement(
            stoppedAt: EpochMilliseconds(2_000),
            dataThrough: EpochMilliseconds(1_500)
        )

        // When
        try store.establish(
            from: .readable(
                switchedAt: EpochMilliseconds(1_000),
                landedAt: nil,
                retirement: retirement
            )
        )

        // Then
        let expected = MigrationState(
            primaryStore: .shared,
            writerBuild: "200",
            hasUnlandedSharedData: true,
            switchedAt: EpochMilliseconds(1_000),
            retirement: retirement
        )
        #expect(store.access == .established(expected))
        #expect(MigrationStateStoreTestSupport.makeStore(in: directory).access == store.access)
    }

    // spectra-scenario: legacy-store-import / A new device
    /// 驗證沒有狀態檔也沒有共用資料庫時，推斷為以 SwiftData 為主
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func establish_全新裝置_以SwiftData為主() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.establish(from: .missing)

        // Then
        let expected = MigrationState(
            primaryStore: .swiftData,
            writerBuild: "200",
            hasUnlandedSharedData: false
        )
        #expect(store.access == .established(expected))
    }

    /// 驗證推斷出的狀態會寫進檔案，重新建立的儲存讀得回來
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    @Test
    func establish_推斷完成_寫入狀態檔() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.establish(from: .unreadable)

        // Then
        let reloaded = MigrationStateStoreTestSupport.makeStore(in: directory)
        #expect(reloaded.access == store.access)
    }

    /// 驗證沒有值的欄位不寫進狀態檔
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func establish_沒有值的欄位_不寫進狀態檔() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.establish(from: .missing)

        // Then
        let object = try MigrationStateStoreTestSupport.readObject(
            at: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )
        let expectedKeys = ["everSharedPrimary", "primaryStore", "schemaVersion", "writerBuild"]
        #expect(object.keys.sorted() == expectedKeys)
    }

    /// 驗證已有狀態檔時不依共用資料庫的紀錄改寫
    ///
    /// - Throws: 暫存目錄建立、寫檔或讀檔失敗時丟出錯誤
    @Test
    func establish_已有狀態檔_不改寫檔案() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let fileURL = MigrationStateStoreTestSupport.stateFileURL(in: directory)
        let original = Data(MigrationStateStoreTestSupport.swiftDataStateJSON.utf8)
        try original.write(to: fileURL)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        try store.establish(from: .unreadable)

        // Then
        #expect(try Data(contentsOf: fileURL) == original)
    }

    /// 驗證寫檔失敗時丟出錯誤，狀態仍是尚未建立
    ///
    /// - Throws: 暫存目錄建立失敗時丟出錯誤
    @Test
    func establish_寫檔失敗_維持尚未建立() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        let store = MigrationStateStoreTestSupport.makeStoreWithFailingWriter(in: directory)

        // When
        let error = #expect(throws: MigrationStateError.self) {
            try store.establish(from: .missing)
        }

        // Then
        guard case .writeFailed? = error else {
            Issue.record("預期寫檔失敗，實際是 \(String(describing: error))")
            return
        }

        #expect(store.access == .notEstablished)
    }

    /// 驗證狀態檔讀不到時不推斷也不改寫，避免把讀不到誤當成沒有
    ///
    /// - Throws: 暫存目錄建立失敗時丟出錯誤
    @Test
    func establish_狀態檔讀不到_丟出notEstablished() throws {
        // Given
        let directory = try MigrationStateStoreTestSupport.makeDirectory()
        defer { MigrationStateStoreTestSupport.removeDirectory(directory) }
        try MigrationStateStoreTestSupport.makeStateFileUnreadable(in: directory)
        let store = MigrationStateStoreTestSupport.makeStore(in: directory)

        // When
        let error = #expect(throws: MigrationStateError.self) {
            try store.establish(from: .missing)
        }

        // Then
        guard case .notEstablished? = error else {
            Issue.record("預期沒有可用的狀態檔，實際是 \(String(describing: error))")
            return
        }

        #expect(store.access == .unreadable)
    }
}

// MARK: - Nested Types

extension MigrationStateStoreEstablishTests {

    /// 一組移轉紀錄的時間與預期的主要來源
    struct TimeCase: Sendable {

        /// 切換時間
        let switchedAt: Int64?

        /// 寫回時間
        let landedAt: Int64?

        /// 預期的主要來源
        let expected: MigrationPrimaryStore
    }
}
