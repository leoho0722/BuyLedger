//
//  SharedLedgerTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedCapabilities
import BuyLedgerSharedData
import BuyLedgerSharedMigration
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// 需要共用資料庫的測試共用的準備與收尾
enum SharedLedgerTestSupport {

}

// MARK: - Internal Method

extension SharedLedgerTestSupport {

    /// 建立一組獨立的共用物件，測試都由這裡建立
    ///
    /// - Parameters:
    ///   - directory: 放共用資料庫與照片的暫存目錄
    ///   - clockEpochMillis: 固定的現在時間；`nil` 時使用系統時間
    ///   - timeZoneID: 固定時區的 IANA 名稱
    ///   - firstWeekday: 固定的每週第一天，1 是週日
    ///   - requiresWriteBack: 是否要先接上寫回掛勾才能寫入
    ///   - reporter: 收畫面 Store 錯誤回報的物件
    /// - Returns: 有自己容器的共用物件
    static func makeEnvironment(
        in directory: TemporaryLedgerDirectory,
        clockEpochMillis: Int64? = nil,
        timeZoneID: String = "Asia/Taipei",
        firstWeekday: Int32 = 1,
        requiresWriteBack: Bool = false,
        reporter: RecordingStoreFaultReporter = RecordingStoreFaultReporter()
    ) -> SharedEnvironment {
        makeSharedEnvironment(
            configuration: directory.configuration(clockEpochMillis: clockEpochMillis),
            bindings: makeBindings(
                timeZoneID: timeZoneID,
                firstWeekday: firstWeekday,
                reporter: reporter
            ),
            requiresWriteBack: requiresWriteBack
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
            generator: StubAiSummaryGenerator()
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
                systemSettings: StubSystemSettingsOpener()
            )
        )
    }

    /// 建立空的共用資料庫後執行測試，結束時關閉並刪除
    ///
    /// - Parameters:
    ///   - clockEpochMillis: 固定的現在時間
    ///   - timeZoneID: 固定時區的 IANA 名稱
    ///   - firstWeekday: 固定的每週第一天，1 是週日
    ///   - requiresWriteBack: 是否要先接上寫回掛勾才能寫入
    ///   - body: 使用共用物件的測試
    /// - Throws: 建立資料庫、`body` 或刪除目錄失敗時丟出錯誤
    static func withLedger(
        clockEpochMillis: Int64 = 1_700_000_000_000,
        timeZoneID: String = "Asia/Taipei",
        firstWeekday: Int32 = 1,
        requiresWriteBack: Bool = false,
        _ body: (KotlinReference<SharedEnvironment>) async throws -> Void
    ) async throws {
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(
            makeEnvironment(
                in: directory,
                clockEpochMillis: clockEpochMillis,
                timeZoneID: timeZoneID,
                firstWeekday: firstWeekday,
                requiresWriteBack: requiresWriteBack
            )
        )
        // 開始匯入會建立空的資料庫，放棄後資料庫仍然開啟
        _ = try await environment.object.makeLegacyImportSession().begin()
        try await body(environment)
        try await environment.object.close()
        try directory.remove()
    }

    /// 建立空的共用資料庫並接上只記錄的寫回掛勾後執行測試，結束時關閉並刪除
    ///
    /// - Parameter body: 使用共用物件的測試，另外收到掛勾的紀錄
    /// - Throws: 建立資料庫、`body` 或刪除目錄失敗時丟出錯誤
    static func withWriteBackRecorder(
        _ body: (KotlinReference<SharedEnvironment>, WriteBackRecorder) async throws -> Void
    ) async throws {
        try await withLedger(requiresWriteBack: true) { environment in
            let recorder = WriteBackRecorder()
            #expect(environment.object.ledgerWriter().attachWriteBack(writeBack: recorder))
            try await body(environment, recorder)
        }
    }

    /// 準備好沒有疑點、允許重做的協調者後執行測試，共用資料庫沒有開啟，也沒有接上寫回掛勾
    ///
    /// - Parameters:
    ///   - direction: 以哪一個資料庫為主
    ///   - body: 使用協調者的測試，另外收到共用物件
    /// - Throws: 建立或刪除暫存目錄、或 `body` 失敗時丟出錯誤
    static func withMirroring(
        direction: MirrorDirection = .beforeSwitch,
        _ body: (LedgerMirroring, KotlinReference<SharedEnvironment>) async throws -> Void
    ) async throws {
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(makeEnvironment(in: directory))
        let mirroring = LedgerMirroring(
            coordinator: LedgerWriteCoordinator(
                stateStore: MigrationStateStoreTestSupport.makeStore(
                    in: directory.locations.rootDirectory
                ),
                writer: KotlinReference(environment.object.ledgerWriter()),
                writeBackPriority: .userInitiated
            ),
            requestComparison: {},
            requestPhotoRepair: { _ in }
        )
        await mirroring.coordinator.use(direction.primaryStore)
        // 沒有序號檔時當成兩邊可能不同，要先結清才會開始重做
        let snapshot = await mirroring.coordinator.takeSnapshot {}
        await mirroring.coordinator.resume(settlingThrough: snapshot.baseline)
        try await body(mirroring, environment)
        await mirroring.coordinator.waitUntilIdle()
        try await environment.object.close()
        try directory.remove()
    }
}
