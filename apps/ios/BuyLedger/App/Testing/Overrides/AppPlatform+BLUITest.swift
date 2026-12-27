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
            migrationFileLocations: configuration.migrationFileLocations,
            userDefaultsStore: production.userDefaultsStore,
            credentialStore: BLUITestCredentialStore(
                credentials: configuration.hasOwnAIKey
                    ? [AISummaryProvider.default.rawValue: BLUITestStubs.stubOwnAPIKey]
                    : [:]
            ),
            settingsService: production.settingsService,
            // UI 測試模式不初始化 Firebase，不可呼叫正式的遙測
            firebaseSetupClient: .noop,
            telemetryService: .previewValue,
            crashDiagnosticsClient: .noop,
            biometricAuthService: Self.makeBiometricAuthService(
                scenario: configuration.biometricScenario
            ),
            calendarReminderService: Self.makeCalendarReminderService(
                access: configuration.calendarAccess
            ),
            openSettingsService: OpenSettingsService(open: { }),
            openWebPage: configuration.shouldShowOpenedAddress
                ? BLUITestOpenedAddressAlert.show
                : nil,
            significantTimeChangeService: production.significantTimeChangeService,
            backendClient: backendClient,
            exchangeRateService: Self.makeExchangeRateService(configuration),
            aiSummaryService: Self.makeAISummaryService(credentialRequests: credentialRequests),
            makeCurrencyMetadataService: { cache in
                Self.makeCurrencyMetadataService(
                    configuration,
                    cache: cache,
                    backend: backendClient
                )
            }
        )
    }
}

// MARK: - Private Method

private extension AppPlatform {

    /// 建立不彈出系統生物辨識提示的本機驗證 Service
    ///
    /// - Parameter scenario: 要模擬的驗證情境
    /// - Returns: 固定回傳測試用的生物辨識 Service
    static func makeBiometricAuthService(
        scenario: BLUITestBiometricScenario
    ) -> BiometricAuthService {
        BiometricAuthService(
            isAvailable: { true },
            authenticate: { _ in
                switch scenario {
                case .success:
                    return .success

                case .successDelayed:
                    // 讓 UI 測試先看到鎖定畫面，並在預設 8 秒的讀取延遲結束前解鎖
                    try? await Task.sleep(for: .seconds(4)) // 失敗可忽略，因為取消延遲後仍回傳成功
                    return .success

                case .failure:
                    // 讓 UI 測試觀察到重試的中間狀態
                    try? await Task.sleep(for: .seconds(3)) // 失敗可忽略，因為取消延遲後仍回傳失敗
                    return .failure
                }
            },
            biometryType: { .faceID }
        )
    }

    /// 建立不觸碰系統行事曆的提醒 Service
    ///
    /// - Parameter access: 要模擬的行事曆權限
    /// - Returns: 只模擬授權與拒絕的行事曆提醒 Service
    static func makeCalendarReminderService(
        access: BLUITestCalendarAccess
    ) -> CalendarReminderService {
        let resolvedAccess: CalendarAccessResult = access == .granted ? .granted : .denied
        return CalendarReminderService(
            currentAccess: { resolvedAccess },
            requestAccess: { resolvedAccess },
            addReminder: { _, _, _ in "ui-test-event-identifier" },
            removeReminder: { _ in }
        )
    }

    /// 建立使用固定匯率表的匯率 Service，依設定改成延遲後失敗
    ///
    /// - Parameter configuration: UI 測試設定
    /// - Returns: 不連線的匯率 Service
    static func makeExchangeRateService(
        _ configuration: BLUITestConfiguration
    ) -> ExchangeRateService {
        guard configuration.loadFailure != .exchangeRatesDelayed else {
            return ExchangeRateService(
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
        }
        return ExchangeRateService(
            fetchLatest: { base throws(APIError) in
                // 固定表以 TWD 為基準，改用其他基準時整表除以該幣別的 TWD 匯率
                guard let baseRate = BLUITestStubs.twdBasedRates[base], baseRate > 0 else {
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
                    rates: BLUITestStubs.twdBasedRates.mapValues {
                        $0 / baseRate
                    },
                    source: "Example Rates"
                )
            }
        )
    }

    /// 建立回傳固定文字的 AI 摘要 Service，最後兩段說明用了誰的憑證、向後端取得的次數與使用的模型
    ///
    /// - Parameter credentialRequests: 後端替身收到幾次憑證請求
    /// - Returns: 固定段落一次送完即結束的 AI 摘要 Service
    static func makeAISummaryService(
        credentialRequests: BLUITestCredentialRequestCounter
    ) -> AISummaryService {
        AISummaryService(
            streamSummary: { _, _, model, credential in
                let source = switch credential {
                case .apiKey(BLUITestStubs.stubOwnAPIKey):
                    "自己的金鑰"

                case .accessToken(BLUITestStubs.aiCredential):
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

    /// 建立不連線的幣別主檔 Service，並依設定包裝讀取失敗
    ///
    /// - Parameters:
    ///   - configuration: UI 測試設定
    ///   - cache: 存放幣別快取的位置
    ///   - backend: 提供幣別清單的後端替身
    /// - Returns: 已套用測試失敗設定的幣別主檔 Service
    static func makeCurrencyMetadataService(
        _ configuration: BLUITestConfiguration,
        cache: any CurrencyCacheProtocol,
        backend: BackendClient
    ) -> CurrencyMetadataService {
        guard configuration.loadFailure != .lookups else {
            let loadError: CurrencyMetadataServiceError = .persistence(
                .storage(BLUITestErrorFactory.persistenceLoadFailed(source: .currencyCodes))
            )
            return CurrencyMetadataService(
                fetchCodes: { () throws(CurrencyMetadataServiceError) in
                    throw loadError
                },
                // 刷新也失敗，避免載入失敗時寫入資料
                refreshIfStale: { _ throws(CurrencyMetadataServiceError) in
                    throw loadError
                }
            )
        }
        return CurrencyMetadataService(
            cache: cache,
            backend: backend,
            now: { configuration.referenceDate }
        )
    }
}

#endif
