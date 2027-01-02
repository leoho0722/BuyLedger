//
//  AppLaunchConfiguratorLaunchPreparerTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation
import Testing

@testable import BuyLedger

/// 組裝啟動準備的單元測試，以真正的共用物件與暫存目錄驗證開始的時機與失敗的紀錄
///
/// - Note: 準備一直沒有結果時不會停止等待，以時間上限讓測試失敗
@Suite(.timeLimit(.hangLimit))
@MainActor
struct AppLaunchConfiguratorLaunchPreparerTests {

    /// 驗證啟動設定執行完之前不開啟帳本，執行完之後建立帳本並寫下啟動紀錄
    ///
    /// - Throws: 存取檔案或關閉共用物件失敗時丟出錯誤
    @Test("啟動設定執行完才開啟帳本")
    func makeLaunchPreparer_啟動設定執行完_才開啟帳本() async throws {
        try await withEnvironment { environment, locations in
            // Given
            var platform = AppPlatform.unset
            platform.launchFileLocations = locations
            let signal = LaunchConfigurationSignal()
            let preparer = AppLaunchConfigurator(platform: platform, mode: .standard)
                .makeLaunchPreparer(environment: environment, configurationSignal: signal)
            let emitter = KotlinReference(RecordingLaunchReadinessEmitter())
            var arrivals = emitter.object.arrivals.makeAsyncIterator()

            // When
            async let preparation: Void = preparer.object.prepare(emitter: emitter.object)
            let first = await arrivals.next()
            let hadDatabaseFile = environment.object.launchLedger().hasDatabaseFile()
            signal.complete()
            try await preparation

            // Then
            #expect(first == .preparing(isUpdatingData: false))
            #expect(!hadDatabaseFile)
            #expect(emitter.object.records.last == .dataAvailable(legacyData: .absent))
            #expect(environment.object.launchLedger().hasDatabaseFile())
            #expect(FileManager.default.fileExists(atPath: locations.recordFile.path))
        }
    }

    // spectra-scenario: persistence-failure-recovery / Crash reporting is not configured yet
    /// 驗證啟動設定執行完之前不送出診斷，執行完之後送出原因，內容不含檔案路徑
    ///
    /// - Throws: 存取檔案或關閉共用物件失敗時丟出錯誤
    @Test("帳本打不開時，啟動設定執行完才送出不含路徑的原因")
    func makeLaunchPreparer_帳本打不開_設定執行完才送出原因() async throws {
        try await withEnvironment { environment, locations in
            // Given
            let messages = EventLog()
            var platform = AppPlatform.unset
            platform.launchFileLocations = locations
            platform.crashDiagnosticsClient = CrashDiagnosticsClient(
                record: { messages.append($0) }
            )
            try FileManager.default.createDirectory(
                at: locations.databaseDirectory,
                withIntermediateDirectories: true
            )
            try Data(repeating: 0x5A, count: 8_192).write(
                to: locations.databaseDirectory.appending(path: "BuyLedger-shared.db")
            )
            let signal = LaunchConfigurationSignal()
            let preparer = AppLaunchConfigurator(platform: platform, mode: .standard)
                .makeLaunchPreparer(environment: environment, configurationSignal: signal)
            let emitter = KotlinReference(RecordingLaunchReadinessEmitter())
            var arrivals = emitter.object.arrivals.makeAsyncIterator()

            // When
            let preparation = Task {
                try await preparer.object.prepare(emitter: emitter.object)
            }
            _ = await arrivals.next()
            let messagesBeforeConfigured = messages.events
            signal.complete()
            let result = await arrivals.next()
            preparation.cancel()
            _ = await preparation.result

            // Then
            #expect(messagesBeforeConfigured.isEmpty)
            #expect(result?.prompt?.explanation == "DAMAGED@false")
            let message = try #require(messages.events.first)
            #expect(messages.events.count == 1)
            #expect(message.hasPrefix("帳本不能使用：DAMAGED"))
            #expect(!message.contains("/"))
            #expect(!message.contains("BuyLedger-shared"))
        }
    }
}

// MARK: - Private Method

private extension AppLaunchConfiguratorLaunchPreparerTests {

    /// 以暫存目錄建立還沒有帳本的共用物件後執行測試，結束時關閉並刪除
    ///
    /// - Parameter body: 使用共用物件與檔案位置的測試
    /// - Throws: 建立目錄、`body`、關閉共用物件或刪除目錄失敗時丟出錯誤
    func withEnvironment(
        _ body: (KotlinReference<SharedEnvironment>, LaunchFileLocations) async throws -> Void
    ) async throws {
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(SharedLedgerTestSupport().makeEnvironment(in: directory))
        try await body(
            environment,
            LaunchFileLocations(rootDirectory: directory.locations.rootDirectory)
        )
        try await environment.object.close()
        try directory.remove()
    }
}
