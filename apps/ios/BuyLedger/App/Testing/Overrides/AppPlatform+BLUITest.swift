//
//  AppPlatform+BLUITest.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

#if DEBUG

import Foundation

// MARK: - Init

extension AppPlatform {

    /// 建立 UI 測試使用的一組：時間、曆法與識別碼固定，外部服務都是不連線的替身
    ///
    /// 語系、時鐘、偏好、設定與重大時間變更的通知沿用正式的實作
    ///
    /// - Parameter configuration: 由啟動參數解析出的 UI 測試設定
    init(configuration: BLUITestConfiguration) {
        let referenceDate = configuration.referenceDate
        let now: @Sendable () -> Date = { referenceDate }
        // 固定 Gregorian／UTC，避免日期分組受執行環境影響
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let identifiers = BLUITestIdentifierSequence()
        let credentialRequests = BLUITestCredentialRequestCounter()
        let backendClient = BackendClient(
            configuration: configuration,
            credentialRequests: credentialRequests
        )
        let production = AppPlatform()
        self.init(
            now: now,
            fixedTime: referenceDate,
            calendar: calendar,
            locale: production.locale,
            makeUUID: { identifiers.next() },
            clock: production.clock,
            appVersion: production.appVersion,
            migrationFileLocations: configuration.migrationFileLocations,
            userDefaultsStore: production.userDefaultsStore,
            credentialStore: BLUITestCredentialStore(
                credentials: configuration.hasOwnAIKey
                    ? [SettingsSnapshot().aiSummaryProvider.rawValue: BLUITestStubs().ownAPIKey]
                    : [:]
            ),
            settingsService: production.settingsService,
            // UI 測試模式不初始化 Firebase，不可呼叫正式的遙測
            firebaseSetupClient: .previewValue,
            telemetryService: .previewValue,
            crashDiagnosticsClient: .previewValue,
            biometricAuthService: BiometricAuthService(
                scenario: configuration.biometricScenario
            ),
            calendarReminderService: CalendarReminderService(
                access: configuration.calendarAccess
            ),
            openSettingsService: OpenSettingsService(open: { }),
            openWebPage: configuration.shouldShowOpenedAddress
                ? BLUITestOpenedAddressAlert().show
                : nil,
            significantTimeChangeService: production.significantTimeChangeService,
            backendClient: backendClient,
            exchangeRateService: ExchangeRateService(configuration: configuration),
            aiSummaryService: AISummaryService(credentialRequests: credentialRequests),
            makeCurrencyMetadataService: { cache in
                CurrencyMetadataService(
                    configuration: configuration,
                    cache: cache,
                    backend: backendClient
                )
            }
        )
    }
}

private extension BiometricAuthService {

    /// 建立不彈出系統生物辨識提示的本機驗證 Service
    ///
    /// - Parameter scenario: 要模擬的驗證情境
    init(scenario: BLUITestBiometricScenario) {
        self.init(
            isAvailable: { true },
            authenticate: { _ in
                if let delay = scenario.delay {
                    try? await Task.sleep(for: delay) // 失敗可忽略，因為取消延遲後仍回傳指定的結果
                }
                return scenario.result
            },
            biometryType: { .faceID }
        )
    }
}

private extension CalendarReminderService {

    /// 建立不觸碰系統行事曆的提醒 Service
    ///
    /// - Parameter access: 要模擬的行事曆權限
    init(access: CalendarAccessResult) {
        self.init(
            currentAccess: { access },
            requestAccess: { access },
            addReminder: { _, _, _ in "ui-test-event-identifier" },
            removeReminder: { _ in }
        )
    }
}

private extension ExchangeRateService {

    /// 建立使用固定匯率表的匯率 Service，依設定改成延遲後失敗
    ///
    /// - Parameter configuration: UI 測試設定
    init(configuration: BLUITestConfiguration) {
        guard configuration.loadFailure?.target != .exchangeRates else {
            self.init(
                fetchLatest: { _ throws(APIError) in
                    if let readDelay = configuration.readDelay {
                        try? await Task.sleep(for: readDelay) // 失敗可忽略，因為取消延遲後仍回傳匯率失敗
                    }
                    throw .transport(
                        underlying: NSError(
                            domain: "com.leoho.BuyLedger.ui-test",
                            code: 3,
                            userInfo: [NSLocalizedDescriptionKey: "UI 測試注入的匯率讀取失敗"]
                        )
                    )
                }
            )
            return
        }
        let rates = BLUITestStubs().twdBasedRates
        self.init(
            fetchLatest: { base throws(APIError) in
                // 固定表以 TWD 為基準，改用其他基準時整表除以該幣別的 TWD 匯率
                guard let baseRate = rates[base], baseRate > 0 else {
                    throw .decoding(
                        underlying: NSError(
                            domain: "com.leoho.BuyLedger.ui-test",
                            code: 4,
                            userInfo: [NSLocalizedDescriptionKey: "UI 測試的匯率表沒有這個基準幣別。"]
                        )
                    )
                }
                return FxRateSnapshot(
                    date: configuration.referenceDate,
                    base: base,
                    rates: rates.mapValues { $0 / baseRate },
                    source: "Example Rates"
                )
            }
        )
    }
}

private extension AISummaryService {

    /// 建立回傳固定文字的 AI 摘要 Service，最後兩段說明用了誰的憑證、向後端取得的次數與使用的模型
    ///
    /// - Parameter credentialRequests: 後端替身收到幾次憑證請求
    init(credentialRequests: BLUITestCredentialRequestCounter) {
        let stubs = BLUITestStubs()
        self.init(
            streamSummary: { _, _, model, credential in
                let source = switch credential {
                case .apiKey(stubs.ownAPIKey):
                    "自己的金鑰"

                case .accessToken(stubs.aiCredential):
                    "BuyLedger 提供"

                default:
                    "不明"
                }
                let issueCount = credentialRequests.count
                return AsyncThrowingStream<String, any Error> { continuation in
                    for chunk in [
                        "## 商品明細總結\n\n",
                        "本批訂單以 3C 配件為主，重點如下：\n\n",
                        "- **熱門品項**：藍牙耳機 x3、保溫瓶 x2\n",
                        "- **金額區間**：單價集中在 NT$300–1,200\n\n",
                        "憑證：\(source)，向後端取得 \(issueCount) 次\n\n",
                        "使用的模型：\(model)\n",
                    ] {
                        continuation.yield(chunk)
                    }
                    continuation.finish()
                }
            }
        )
    }
}

private extension CurrencyMetadataService {

    /// 建立不連線的幣別主檔 Service，並依設定包裝讀取失敗
    ///
    /// - Parameters:
    ///   - configuration: UI 測試設定
    ///   - cache: 存放幣別快取的位置
    ///   - backend: 提供幣別清單的後端替身
    init(
        configuration: BLUITestConfiguration,
        cache: any CurrencyCacheProtocol,
        backend: BackendClient
    ) {
        guard configuration.loadFailure?.target != .lookups else {
            let loadError: CurrencyMetadataServiceError = .persistence(
                .storage(
                    .fetchFailed(
                        underlying: NSError(
                            domain: "com.leoho.BuyLedger.ui-test",
                            code: 1,
                            userInfo: [
                                NSLocalizedDescriptionKey: "UI 測試注入的載入失敗 (currencyCodes)"
                            ]
                        )
                    )
                )
            )
            self.init(
                fetchCodes: { () throws(CurrencyMetadataServiceError) in
                    throw loadError
                },
                // 刷新也失敗，避免載入失敗時寫入資料
                refreshIfStale: { _ throws(CurrencyMetadataServiceError) in
                    throw loadError
                }
            )
            return
        }
        self.init(
            cache: cache,
            backend: backend,
            now: { configuration.referenceDate }
        )
    }
}

#endif
