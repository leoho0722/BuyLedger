//
//  LaunchLedgerBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation
import Testing

@testable import BuyLedger

/// Swift 端使用啟動準備的帳本入口的單元測試，每個入口至少呼叫一次
struct LaunchLedgerBridgeTests {

    /// 驗證沒有帳本時回報沒有帳本，建立與移開之後都是可以使用的空帳本
    ///
    /// - Throws: 呼叫共用物件或存取檔案失敗時丟出錯誤
    @Test("沒有帳本時建立，移開之後仍是空的帳本")
    func launchLedger_沒有帳本_建立與移開後可以使用() async throws {
        try await withLaunchLedger { ledger, directory in
            // Given
            let target = directory.locations.rootDirectory.appending(path: "moved")

            // When
            let missing = try await ledger.object.openAndCheck()
            let hadFile = ledger.object.hasDatabaseFile()
            let created = try await ledger.object.create()
            try await ledger.object.cleanUpPhotos()
            let moved = try await ledger.object.moveAside(targetDirectory: target.path)
            let opened = try await ledger.object.openAndCheck()

            // Then
            #expect(missing is SharedData.LaunchLedgerResult.Missing)
            #expect(!hadFile)
            #expect(created is SharedData.LaunchLedgerResult.Usable)
            #expect(moved == .MOVED)
            #expect(opened is SharedData.LaunchLedgerResult.Usable)
            #expect(ledger.object.hasDatabaseFile())
            #expect(try await ledger.object.checkContents() == .NO_ORDERS)
            #expect(FileManager.default.fileExists(atPath: target.path))
        }
    }

    /// 驗證毀損與打不開回報不同的原因，兩種都帶有可以選的處置
    ///
    /// - Throws: 呼叫共用物件或存取檔案失敗時丟出錯誤
    @Test("毀損與打不開回報不同的原因")
    func openAndCheck_毀損與打不開_原因不同() async throws {
        try await withLaunchLedger { ledger, directory in
            // Given
            let databaseURL = directory.locations.sharedDatabaseDirectory
                .appending(path: "BuyLedger-shared.db")
            try FileManager.default.createDirectory(
                at: directory.locations.sharedDatabaseDirectory,
                withIntermediateDirectories: true
            )
            try Data(repeating: 1, count: 8_192).write(to: databaseURL)

            // When
            let damaged = try await ledger.object.openAndCheck()
            try FileManager.default.removeItem(at: databaseURL)
            try FileManager.default.createDirectory(
                at: databaseURL,
                withIntermediateDirectories: false
            )
            let unreadable = try await ledger.object.openAndCheck()

            // Then
            let damagedReason = (damaged as? SharedData.LaunchLedgerResult.Failed)?.reason
            let unreadableReason = (unreadable as? SharedData.LaunchLedgerResult.Failed)?.reason
            #expect(damagedReason == .DAMAGED)
            #expect(unreadableReason == .UNREADABLE)
            #expect(damagedReason?.choices.map(\.resolution) == [.RETRY, .MOVE_ASIDE])
        }
    }

    /// 驗證原因寫成字串後讀得回來，不認得的字串沒有結果
    @Test("原因寫成字串後讀得回來")
    func decodeLaunchFailure_寫入後讀回_內容相同() {
        // Given
        let failure = SharedData.LaunchFailure(reason: .DAMAGED, hasUnfinishedMove: true)
        let companion = SharedData.LaunchFailure.Companion.shared

        // When
        let decoded = decodeLaunchFailure(explanation: failure.encode())

        // Then
        #expect(decoded?.reason == .DAMAGED)
        #expect(decoded?.hasUnfinishedMove == true)
        #expect(companion.decode(explanation: failure.encode()) == decoded)
        #expect(decodeLaunchFailure(explanation: "storeUnreadable") == nil)
    }

    /// 驗證保存的原因名稱與處置代碼都找得回來，不認得的沒有結果
    @Test("原因的名稱與處置的代碼找得回來")
    func find_保存的名稱與代碼_找回原本的值() {
        // Given
        let reasons = SharedData.LaunchFailureReason.Companion.shared
        let resolutions = SharedData.LaunchResolution.Companion.shared

        // When
        let foundReasons = SharedData.LaunchFailureReason.allCases.map {
            reasons.find(name: $0.description)
        }
        let foundResolutions = SharedData.LaunchResolution.allCases.map {
            resolutions.find(code: $0.code)
        }

        // Then
        #expect(foundReasons == SharedData.LaunchFailureReason.allCases)
        #expect(foundResolutions == SharedData.LaunchResolution.allCases)
        #expect(reasons.find(name: "unknown") == nil)
        #expect(resolutions.find(code: "unknown") == nil)
    }
}

// MARK: - Private Method

private extension LaunchLedgerBridgeTests {

    /// 以還沒有任何檔案的暫存目錄執行測試，結束時關閉並刪除
    ///
    /// - Parameter body: 使用帳本入口與暫存目錄的測試
    /// - Throws: `body`、關閉或刪除目錄失敗時丟出錯誤
    func withLaunchLedger(
        _ body: (
            KotlinReference<any SharedData.LaunchLedger>,
            TemporaryLedgerDirectory
        ) async throws -> Void
    ) async throws {
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(SharedLedgerTestSupport().makeEnvironment(in: directory))
        try await body(KotlinReference(environment.object.launchLedger()), directory)
        try await environment.object.close()
        try directory.remove()
    }
}
