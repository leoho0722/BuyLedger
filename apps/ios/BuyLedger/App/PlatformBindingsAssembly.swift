//
//  PlatformBindingsAssembly.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import Foundation

/// 組裝交給共用模組的平台功能
///
/// - Note: 建立共用容器時就要交出，這時資料庫還沒開啟，所以只有被呼叫時才取用服務
struct PlatformBindingsAssembly {

    // MARK: - Properties

    /// 系統功能與系統值
    let platform: AppPlatform

    /// 共用容器建立之後才組成的幣別主檔服務
    let currencyMetadata: DeferredCurrencyMetadata

    /// App 回到前景的訊號
    let foregroundSignal: AppForegroundSignal
}

// MARK: - Internal Method

extension PlatformBindingsAssembly {

    /// 建立平台功能，不呼叫任何服務
    ///
    /// - Returns: 建立共用容器時傳入的平台功能
    func makeBindings() -> IosPlatformBindings {
        IosPlatformBindings(
            storeFaultReporter: SharedStoreFaultReporter(),
            network: IosNetworkBindings(
                exchangeRates: makeExchangeRateProvider(),
                currencyCatalog: makeCurrencyCatalogProvider(),
                backendAi: makeBackendAiProvider()
            ),
            aiSummary: IosAiSummaryBindings(
                generator: makeAiSummaryGenerator(),
                userCredentials: makeUserCredentialStorage()
            ),
            device: IosDeviceBindings(
                preferences: makePreferenceStorage(),
                biometrics: makeBiometricAuthenticator(),
                calendar: makeLedgerCalendarSource(),
                environmentEvents: makeEnvironmentEvents(),
                calendarReminders: makeCalendarReminderScheduler(),
                systemSettings: makeSystemSettingsOpener(),
                telemetry: makeTelemetryCollector()
            )
        )
    }

    /// 建立匯率能力
    ///
    /// - Returns: 包住 `exchangeRateService` 的實作
    func makeExchangeRateProvider() -> SharedExchangeRateProvider {
        let service = platform.exchangeRateService
        return SharedExchangeRateProvider { service }
    }

    /// 建立幣別清單能力
    ///
    /// - Returns: 包住 `currencyMetadataService` 的實作
    func makeCurrencyCatalogProvider() -> SharedCurrencyCatalogProvider {
        let currencyMetadata = currencyMetadata
        return SharedCurrencyCatalogProvider(makeService: { currencyMetadata.current() })
    }

    /// 建立向後端取得 AI 憑證與模型選單的能力
    ///
    /// - Returns: 包住 `backendClient` 的實作
    func makeBackendAiProvider() -> SharedBackendAiProvider {
        let client = platform.backendClient
        return SharedBackendAiProvider(makeClient: { client })
    }

    /// 建立 AI 摘要能力
    ///
    /// - Returns: 包住 `aiSummaryService` 的實作
    func makeAiSummaryGenerator() -> SharedAiSummaryGenerator {
        let service = platform.aiSummaryService
        return SharedAiSummaryGenerator { service }
    }

    /// 建立自填金鑰的安全儲存能力
    ///
    /// - Returns: 讀寫 `credentialStore` 的實作
    func makeUserCredentialStorage() -> SharedSecureCredentialStorage {
        let store = platform.credentialStore
        return SharedSecureCredentialStorage(makeStore: { store })
    }

    /// 建立偏好儲存能力
    ///
    /// - Returns: 讀寫 `userDefaultsStore` 的實作
    func makePreferenceStorage() -> SharedPreferenceStorage {
        let store = platform.userDefaultsStore
        return SharedPreferenceStorage(makeStore: { store }, notificationCenter: .default)
    }

    /// 建立本機驗證能力
    ///
    /// - Returns: 包住 `biometricAuthService` 的實作
    func makeBiometricAuthenticator() -> SharedBiometricAuthenticator {
        let service = platform.biometricAuthService
        return SharedBiometricAuthenticator(locale: platform.locale) { service }
    }

    /// 建立曆法能力
    ///
    /// - Returns: 讀取 `calendar` 的實作，系統的曆法或時區改變時讀到新的值
    func makeLedgerCalendarSource() -> SharedLedgerCalendarSource {
        let calendar = platform.calendar
        return SharedLedgerCalendarSource { calendar }
    }

    /// 建立行事曆提醒能力
    ///
    /// - Returns: 包住 `calendarReminderService` 的實作
    func makeCalendarReminderScheduler() -> SharedCalendarReminderScheduler {
        let service = platform.calendarReminderService
        return SharedCalendarReminderScheduler { service }
    }

    /// 建立開啟系統設定頁的能力
    ///
    /// - Returns: 包住 `openSettingsService` 的實作
    func makeSystemSettingsOpener() -> SharedSystemSettingsOpener {
        let service = platform.openSettingsService
        return SharedSystemSettingsOpener { service }
    }

    /// 建立收集紀錄的能力
    ///
    /// - Returns: 包住 `telemetryService` 的實作
    func makeTelemetryCollector() -> SharedTelemetryCollector {
        let service = platform.telemetryService
        return SharedTelemetryCollector { service }
    }

    /// 建立環境事件能力
    ///
    /// - Returns: 回報前景訊號與 `significantTimeChangeService` 的實作
    func makeEnvironmentEvents() -> SharedAppEnvironmentEvents {
        let foregroundSignal = foregroundSignal
        return SharedAppEnvironmentEvents(
            makeForegroundEvents: {
                foregroundSignal.events()
            },
            makeSignificantTimeChanges: platform.significantTimeChangeService.changes
        )
    }
}
