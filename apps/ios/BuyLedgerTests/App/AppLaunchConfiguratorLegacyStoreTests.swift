//
//  AppLaunchConfiguratorLegacyStoreTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 啟動時準備切換之前使用的 SwiftData 的單元測試
struct AppLaunchConfiguratorLegacyStoreTests {

    /// 驗證準備時不開啟資料庫，匯入開啟之後讀到檔案裡的資料，正常開啟時不送出診斷訊息
    ///
    /// - Throws: 暫存目錄或資料庫建立、寫入或讀取失敗時丟出錯誤
    @Test("準備時不開啟，開啟之後讀到檔案裡的資料")
    func makeLegacyStore_有資料庫檔案_匯入時才開啟並讀到資料() async throws {
        // Given
        let directory = try makeDirectory()
        defer {
            try? FileManager.default.removeItem(at: directory) // 失敗可忽略，因為目錄名稱含 UUID，不影響其他測試
        }
        let storeURL = directory.appending(path: "BuyLedger.store")
        try insertPaymentMethod(named: "現金", at: storeURL)
        let legacyStore = AppLaunchConfigurator(platform: .unset, mode: .unitTest)
            .makeLegacyStore(at: storeURL)

        // When
        let accessBeforeOpening = legacyStore.access
        let access = TestContainerCreationLock.withLock { legacyStore.open() }
        let names = try await legacyStore.read { context throws(PersistenceError) in
            try PersistenceError.mapFetch {
                try context.fetch(FetchDescriptor<PaymentMethodRecord>()).map(\.name)
            }
        }

        // Then
        #expect(legacyStore.fileURL == storeURL)
        #expect(accessBeforeOpening == .notOpened)
        #expect(access == .opened)
        #expect(names == ["現金"])
    }

    /// 驗證資料庫打不開時記為不能匯入，並送出一次帶著原因的診斷訊息
    ///
    /// - Throws: 暫存目錄或檔案建立失敗時丟出錯誤
    @Test("資料庫打不開時不能匯入，並送出一次診斷訊息")
    func makeLegacyStore_資料庫打不開_不能匯入並送出診斷() throws {
        // Given
        let directory = try makeDirectory()
        defer {
            try? FileManager.default.removeItem(at: directory) // 失敗可忽略，因為目錄名稱含 UUID，不影響其他測試
        }
        let blockedParent = directory.appending(path: "blocked-parent")
        try Data([0x01]).write(to: blockedParent)
        let messages = LockedValue<[String]>([])
        var platform = AppPlatform.unset
        platform.crashDiagnosticsClient = CrashDiagnosticsClient { message in
            messages.withValue {
                $0.append(message)
            }
        }
        let legacyStore = AppLaunchConfigurator(platform: platform, mode: .unitTest)
            .makeLegacyStore(at: blockedParent.appending(path: "BuyLedger.store"))

        // When
        let accesses = TestContainerCreationLock.withLock {
            [legacyStore.open(), legacyStore.open()]
        }

        // Then
        #expect(accesses == [.unopenable, .unopenable])
        #expect(legacyStore.access == .unopenable)
        #expect(messages.value.count == 1)
        #expect(messages.value.first?.hasPrefix("SwiftData store could not open: ") == true)
    }

    /// 驗證正式的資料庫在 Application Support 目錄，更新 App 之後仍讀得到之前的版本留下的檔案
    @Test("正式的資料庫在 Application Support 目錄")
    func defaultStoreURL_正式的位置_在ApplicationSupport目錄() {
        // When
        let storeURL = PersistenceContainer.defaultStoreURL

        // Then
        #expect(storeURL.lastPathComponent == "BuyLedger.store")
        #expect(
            storeURL.deletingLastPathComponent().standardizedFileURL
                == URL.applicationSupportDirectory.standardizedFileURL
        )
    }
}

// MARK: - Private Method

private extension AppLaunchConfiguratorLegacyStoreTests {

    /// 建立這個測試專用的暫存目錄
    ///
    /// - Returns: 名稱含 UUID 的目錄
    /// - Throws: 目錄建立失敗時丟出錯誤
    func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "LegacyStoreTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    /// 建立資料庫檔案並寫入一個付款方式，結束時關閉
    ///
    /// - Parameters:
    ///   - name: 付款方式的名稱
    ///   - storeURL: 資料庫檔案的位置
    /// - Throws: 資料庫建立或寫入失敗時丟出錯誤
    func insertPaymentMethod(named name: String, at storeURL: URL) throws {
        let container = try TestContainerCreationLock.withLock { () throws(PersistenceError) in
            try PersistenceContainer(storeURL: storeURL).makePersistentForTesting()
        }
        let context = ModelContext(container)
        context.insert(PaymentMethodRecord(name: name))
        try context.save()
    }
}
