//
//  SharedLedgerTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedCapabilities
import BuyLedgerSharedMigration
import BuyLedgerSharedPresentation
import Foundation
import SQLite3

@testable import BuyLedger

/// 需要共用資料庫的測試共用的準備與收尾
enum SharedLedgerTestSupport {}

// MARK: - Internal Method

extension SharedLedgerTestSupport {

    /// 建立一組獨立的共用物件，測試都由這裡建立
    ///
    /// - Parameters:
    ///   - directory: 放共用資料庫與照片的暫存目錄
    ///   - clockEpochMillis: 固定的現在時間；`nil` 時使用系統時間
    ///   - timeZoneID: 固定時區的 IANA 名稱
    ///   - firstWeekday: 固定的每週第一天，1 是週日
    ///   - reporter: 收畫面 Store 錯誤回報的物件
    /// - Returns: 有自己容器的共用物件
    static func makeEnvironment(
        in directory: TemporaryLedgerDirectory,
        clockEpochMillis: Int64? = nil,
        timeZoneID: String = "Asia/Taipei",
        firstWeekday: Int32 = 1,
        reporter: RecordingStoreFaultReporter = RecordingStoreFaultReporter()
    ) -> SharedEnvironment {
        makeSharedEnvironment(
            configuration: directory.configuration(clockEpochMillis: clockEpochMillis),
            bindings: makeBindings(
                timeZoneID: timeZoneID,
                firstWeekday: firstWeekday,
                reporter: reporter
            )
        )
    }

    /// 建立測試用的平台功能；能力都是固定內容的替身，不連網也不讀 `UserDefaults`
    ///
    /// - Parameters:
    ///   - timeZoneID: 固定時區的 IANA 名稱
    ///   - firstWeekday: 固定的每週第一天，1 是週日
    ///   - reporter: 收畫面 Store 錯誤回報的物件
    ///   - backendAi: 向後端取得 AI 憑證與模型選單的能力，預設固定發放假憑證
    ///   - aiSummary: AI 摘要相關的能力，預設不送出任何片段
    ///   - preferences: 偏好儲存，預設只放在記憶體
    /// - Returns: 以 `reporter` 與替身組成的平台功能
    static func makeBindings(
        timeZoneID: String = "Asia/Taipei",
        firstWeekday: Int32 = 1,
        reporter: any SharedPresentation.StoreFaultReporter = RecordingStoreFaultReporter(),
        backendAi: any SharedCapabilities.BackendAiService = StubBackendAiService(),
        aiSummary: IosAiSummaryBindings = IosAiSummaryBindings(
            generator: StubAiSummaryGenerator(),
            userCredentials: SharedSecureCredentialStorage(makeStore: { MockCredentialStore() })
        ),
        preferences: any SharedCapabilities.PreferenceStorage = InMemoryPreferenceStorage()
    ) -> IosPlatformBindings {
        IosPlatformBindings(
            storeFaultReporter: reporter,
            network: IosNetworkBindings(
                exchangeRates: StubExchangeRateProvider(),
                currencyCatalog: StubCurrencyCatalogProvider(),
                backendAi: backendAi
            ),
            aiSummary: aiSummary,
            device: IosDeviceBindings(
                preferences: preferences,
                biometrics: StubBiometricAuthenticator(),
                calendar: StubLedgerCalendarSource(
                    timeZoneID: timeZoneID,
                    firstWeekday: firstWeekday
                ),
                environmentEvents: StubAppEnvironmentEvents(),
                calendarReminders: StubCalendarReminderScheduler(),
                systemSettings: StubSystemSettingsOpener(),
                telemetry: StubTelemetryCollector()
            )
        )
    }

    /// 建立空的共用資料庫後執行測試，結束時關閉並刪除
    ///
    /// - Parameters:
    ///   - clockEpochMillis: 固定的現在時間
    ///   - timeZoneID: 固定時區的 IANA 名稱
    ///   - firstWeekday: 固定的每週第一天，1 是週日
    ///   - tableName: 寫不進新資料的資料表，用來模擬寫入失敗；`nil` 時全部可以寫入
    ///   - body: 使用共用物件的測試
    /// - Throws: 建立資料庫、`body` 或刪除目錄失敗時丟出錯誤
    static func withLedger(
        clockEpochMillis: Int64 = 1_700_000_000_000,
        timeZoneID: String = "Asia/Taipei",
        firstWeekday: Int32 = 1,
        rejectingInsertsInto tableName: String? = nil,
        _ body: (KotlinReference<SharedEnvironment>) async throws -> Void
    ) async throws {
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(
            makeEnvironment(
                in: directory,
                clockEpochMillis: clockEpochMillis,
                timeZoneID: timeZoneID,
                firstWeekday: firstWeekday
            )
        )
        // 開始匯入會建立空的資料庫，放棄後資料庫仍然開啟
        _ = try await environment.object.makeLegacyImportSession().begin()
        if let tableName {
            _ = try SQLiteTestDatabase.firstColumnValues(
                of: """
                    CREATE TRIGGER rejectInserts BEFORE INSERT ON \(tableName)
                    BEGIN SELECT RAISE(ABORT, 'rejected'); END
                    """,
                at: directory.locations.sharedDatabaseDirectory
                    .appending(path: "BuyLedger-shared.db"),
                flags: SQLITE_OPEN_READWRITE
            )
        }
        try await body(environment)
        try await environment.object.close()
        try directory.remove()
    }
}
