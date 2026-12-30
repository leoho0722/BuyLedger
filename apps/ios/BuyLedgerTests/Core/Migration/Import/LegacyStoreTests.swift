//
//  LegacyStoreTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// `LegacyStore` 的單元測試，涵蓋開啟的時機與次數
struct LegacyStoreTests {

    /// 驗證查看狀況時只看檔案在不在，不會開啟資料庫
    ///
    /// - Throws: 暫存目錄或檔案建立、刪除失敗時丟出錯誤
    @Test("查看狀況時只看檔案，不會開啟")
    func access_還沒開啟_只看檔案在不在() throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let storeURL = directory.locations.rootDirectory.appending(path: "BuyLedger.store")
        let openingCount = LockedValue(0)
        let legacyStore = makeStore(fileURL: storeURL, counting: openingCount)

        // When
        let accessWithoutFile = legacyStore.access
        try Data([0x01]).write(to: storeURL)
        let accessWithFile = legacyStore.access

        // Then
        #expect(accessWithoutFile == .missing)
        #expect(accessWithFile == .notOpened)
        #expect(legacyStore.hasStore)
        #expect(openingCount.value == 0)
        try directory.remove()
    }

    // spectra-scenario: order-write-integrity / Database instance is reused
    /// 驗證同時與重複要求時只開啟一次，讀寫都使用同一個資料庫
    ///
    /// - Throws: 寫入或讀取失敗時丟出錯誤
    @Test("同時與重複要求時只開啟一次")
    func open_同時與重複要求_只開啟一次() async throws {
        // Given
        let openingCount = LockedValue(0)
        let legacyStore = makeStore(fileURL: nil, counting: openingCount)

        // When
        let accesses: [LegacyStoreAccess] = await withTaskGroup { group in
            for _ in 1...20 {
                group.addTask {
                    legacyStore.open()
                }
            }
            return await group.reduce(into: []) { $0.append($1) }
        }
        try await legacyStore.write { context throws(PersistenceError) in
            context.insert(PaymentMethodRecord(name: "現金"))
        }
        let count = try await legacyStore.read { context throws(PersistenceError) in
            try PersistenceError.mapFetch {
                try context.fetchCount(FetchDescriptor<PaymentMethodRecord>())
            }
        }

        // Then
        #expect(accesses == Array(repeating: .opened, count: 20))
        #expect(count == 1)
        #expect(openingCount.value == 1)
    }

    /// 驗證打不開時記為打不開，之後不再嘗試；檔案仍然算存在，才能提供復原
    ///
    /// - Throws: 暫存目錄或檔案建立、刪除失敗時丟出錯誤
    @Test("打不開之後不再嘗試開啟")
    func open_資料庫打不開_記為打不開且不再嘗試() throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let storeURL = directory.locations.rootDirectory.appending(path: "BuyLedger.store")
        try Data([0x01]).write(to: storeURL)
        let openingCount = LockedValue(0)
        let legacyStore = makeStore(
            fileURL: storeURL,
            isAvailable: false,
            counting: openingCount
        )

        // When
        let accesses = [legacyStore.open(), legacyStore.open(), legacyStore.access]

        // Then
        #expect(accesses == [.unopenable, .unopenable, .unopenable])
        #expect(legacyStore.hasStore)
        #expect(openingCount.value == 1)
        try directory.remove()
    }
}

// MARK: - Private Method

private extension LegacyStoreTests {

    /// 建立計算開啟次數的 SwiftData，內容是空的記憶體資料庫
    ///
    /// - Parameters:
    ///   - fileURL: 資料庫檔案的位置，資料只在記憶體時為 `nil`
    ///   - isAvailable: 開啟的結果是否正常
    ///   - openingCount: 每開啟一次加一
    /// - Returns: 還沒有開啟的 SwiftData
    func makeStore(
        fileURL: URL?,
        isAvailable: Bool = true,
        counting openingCount: LockedValue<Int>
    ) -> LegacyStore {
        LegacyStore(debugFileURL: fileURL) {
            openingCount.withValue {
                $0 += 1
            }
            let container = TestContainerCreationLock.withLock {
                PersistenceContainer.InMemory(context: .testing).makeContainer()
            }
            return LegacyStore.Opening(
                database: BuyLedgerDatabase(
                    modelContainer: container,
                    resolveStoreDirectory: nil
                ),
                isAvailable: isAvailable
            )
        }
    }
}
