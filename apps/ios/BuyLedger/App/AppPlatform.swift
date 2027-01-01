//
//  AppPlatform.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// App 啟動時建立一次的系統功能、系統值與檔案位置；正式 App、UI 測試與 Preview 各有一組
///
/// 只有這裡讀取系統的時間、曆法、語系、時鐘與產生識別碼，其他物件一律由 `init` 收到
struct AppPlatform: Sendable {

    // MARK: - Properties

    /// 取得目前時間
    var now: @Sendable () -> Date

    /// UI 測試固定的目前時間，共用模組的時鐘一起固定，兩端才不會有兩個「現在」；沒有固定時為 `nil`
    var fixedTime: Date?

    /// 帳本使用的曆法與時區
    var calendar: Calendar

    /// 系統的語言與地區
    var locale: Locale

    /// 產生識別碼
    var makeUUID: @Sendable () -> UUID

    /// 顯示寫入失敗通知之前等待使用的時鐘
    var clock: any Clock<Duration>

    /// 設定頁與遷移紀錄使用的 App 版本文字
    var appVersion: String

    /// 資料遷移、共用資料庫與照片的檔案位置
    var migrationFileLocations: MigrationFileLocations

    /// 偏好的儲存
    var userDefaultsStore: any UserDefaultsStoreProtocol

    /// 使用者自填金鑰的安全儲存
    var credentialStore: any CredentialStoreProtocol

    /// 讀寫使用者設定
    var settingsService: SettingsService

    /// 啟動時設定 Firebase 與 App Check
    var firebaseSetupClient: FirebaseSetupClient

    /// 啟用遙測並送出資料遷移的摘要
    var telemetryService: TelemetryService

    /// 記錄啟動時的診斷訊息
    var crashDiagnosticsClient: CrashDiagnosticsClient

    /// 裝置的本機驗證
    var biometricAuthService: BiometricAuthService

    /// 系統行事曆的提醒
    var calendarReminderService: CalendarReminderService

    /// 開啟系統設定頁
    var openSettingsService: OpenSettingsService

    /// 取代系統開啟網頁的方式，UI 測試用來顯示網址；正式 App 為 `nil`，由系統開啟瀏覽器
    var openWebPage: (@MainActor @Sendable (_ address: URL) -> Void)?

    /// 跨日與校時的通知
    var significantTimeChangeService: SignificantTimeChangeService

    /// 呼叫後端，取得 AI 摘要的憑證與模型選單
    var backendClient: BackendClient

    /// 讀取匯率
    var exchangeRateService: ExchangeRateService

    /// 產生 AI 摘要
    var aiSummaryService: AISummaryService

    /// 以存放快取的位置建立幣別主檔服務；快取在共用資料庫，要等共用容器建立之後才有
    var makeCurrencyMetadataService: MakeCurrencyMetadataService
}

// MARK: - Init

extension AppPlatform {

    /// 建立正式 App 使用的一組
    init() {
        let now: @Sendable () -> Date = { Date() }
        let userDefaultsStore = UserDefaultsStore(suiteName: nil)
        let bundleIdentifier = Bundle.main.bundleIdentifier ?? "com.leoho.BuyLedger"
        let backend = BackendClient(
            httpClient: HTTPClient(session: URLSession(configuration: .default)),
            configurationStore: AppConfigurationStore(bundle: .main),
            tokenSource: AppCheckTokenSource(clock: ContinuousClock())
        )
        self.init(
            now: now,
            fixedTime: nil,
            calendar: .autoupdatingCurrent,
            locale: .autoupdatingCurrent,
            makeUUID: { UUID() },
            clock: ContinuousClock(),
            appVersion: Bundle.main.appVersion,
            migrationFileLocations: MigrationFileLocations(
                rootDirectory: .applicationSupportDirectory
            ),
            userDefaultsStore: userDefaultsStore,
            // 服務名稱決定找不找得到已存的金鑰，發佈後不可以改
            credentialStore: KeychainCredentialStore(
                service: "\(bundleIdentifier).user-credentials"
            ),
            settingsService: SettingsService(userDefaultsStore: userDefaultsStore),
            firebaseSetupClient: FirebaseSetupClient(),
            telemetryService: TelemetryService(client: FirebaseTelemetryClient()),
            crashDiagnosticsClient: CrashDiagnosticsClient(client: FirebaseTelemetryClient()),
            biometricAuthService: BiometricAuthService(),
            calendarReminderService: CalendarReminderService(),
            openSettingsService: OpenSettingsService(),
            openWebPage: nil,
            significantTimeChangeService: SignificantTimeChangeService(
                notificationCenter: .default
            ),
            backendClient: backend,
            exchangeRateService: ExchangeRateService(backend: backend),
            aiSummaryService: AISummaryService(),
            makeCurrencyMetadataService: { cache in
                CurrencyMetadataService(cache: cache, backend: backend, now: now)
            }
        )
    }
}

// MARK: - Nested Types

extension AppPlatform {

    /// `makeCurrencyMetadataService` 的函式型別
    ///
    /// - Parameter cache: 幣別快取
    /// - Returns: 讀取與更新支援幣別清單的服務
    typealias MakeCurrencyMetadataService = @Sendable (
        _ cache: any CurrencyCacheProtocol
    ) -> CurrencyMetadataService
}

// MARK: - Computed Properties

extension AppPlatform {

    /// 固定時間時畫面使用的時區，和帳本的曆法相同；沒有固定時為 `nil`，畫面跟著裝置的時區
    var fixedTimeZone: TimeZone? {
        fixedTime == nil ? nil : calendar.timeZone
    }
}

#if DEBUG

extension AppPlatform {

    /// Preview 使用的一組：時間、曆法與識別碼來自系統，其他都是不連線、不保存的固定內容
    static var previewValue: Self {
        let now: @Sendable () -> Date = { Date() }
        return Self(
            now: now,
            fixedTime: nil,
            calendar: .autoupdatingCurrent,
            locale: .autoupdatingCurrent,
            makeUUID: { UUID() },
            clock: ContinuousClock(),
            appVersion: Bundle.main.appVersion,
            migrationFileLocations: MigrationFileLocations(
                rootDirectory: .applicationSupportDirectory
            ),
            userDefaultsStore: PreviewUserDefaultsStore(),
            credentialStore: PreviewCredentialStore(),
            settingsService: .previewValue,
            firebaseSetupClient: .previewValue,
            telemetryService: .previewValue,
            crashDiagnosticsClient: .previewValue,
            biometricAuthService: .previewValue,
            calendarReminderService: .previewValue,
            openSettingsService: .previewValue,
            openWebPage: nil,
            significantTimeChangeService: .previewValue,
            backendClient: .previewValue,
            exchangeRateService: .previewValue,
            aiSummaryService: .previewValue,
            makeCurrencyMetadataService: { cache in
                CurrencyMetadataService(cache: cache, backend: .previewValue, now: now)
            }
        )
    }
}

#endif
