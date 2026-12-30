//
//  SharedLedgerTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedCapabilities
import BuyLedgerSharedPresentation
import Foundation

@testable import BuyLedger

/// 建立測試使用的共用物件與平台功能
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
}
