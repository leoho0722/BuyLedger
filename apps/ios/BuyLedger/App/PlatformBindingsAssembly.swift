//
//  PlatformBindingsAssembly.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import ComposableArchitecture
import Foundation

/// 組裝交給共用模組的平台功能
///
/// - Note: 共用容器比資料庫早建立，各實作被呼叫時才取用 `@Dependency`
struct PlatformBindingsAssembly {

    // MARK: - Properties

    /// App 回到前景的訊號
    let foregroundSignal: AppForegroundSignal
}

// MARK: - Internal Method

extension PlatformBindingsAssembly {

    /// 建立平台功能，不取用任何依賴
    ///
    /// - Returns: 建立共用容器時傳入的平台功能
    func makeBindings() -> IosPlatformBindings {
        IosPlatformBindings(
            storeFaultReporter: SharedStoreFaultReporter(),
            network: IosNetworkBindings(
                exchangeRates: makeExchangeRateProvider(),
                currencyCatalog: makeCurrencyCatalogProvider()
            ),
            aiSummary: IosAiSummaryBindings(
                generator: makeAiSummaryGenerator(),
                credentialReader: makeCredentialReader()
            ),
            device: IosDeviceBindings(
                preferences: makePreferenceStorage(),
                biometrics: makeBiometricAuthenticator(),
                calendar: makeLedgerCalendarSource(),
                environmentEvents: makeEnvironmentEvents(),
                calendarReminders: makeCalendarReminderScheduler(),
                systemSettings: makeSystemSettingsOpener()
            )
        )
    }

    /// 建立匯率能力
    ///
    /// - Returns: 包住 `exchangeRateService` 的實作
    func makeExchangeRateProvider() -> SharedExchangeRateProvider {
        SharedExchangeRateProvider {
            @Dependency(\.exchangeRateService) var exchangeRateService
            return exchangeRateService
        }
    }

    /// 建立幣別清單能力
    ///
    /// - Returns: 包住 `currencyMetadataService` 的實作
    func makeCurrencyCatalogProvider() -> SharedCurrencyCatalogProvider {
        SharedCurrencyCatalogProvider(makeService: {
            @Dependency(\.currencyMetadataService) var currencyMetadataService
            return currencyMetadataService
        })
    }

    /// 建立 AI 摘要能力
    ///
    /// - Returns: 包住 `aiSummaryService` 的實作
    func makeAiSummaryGenerator() -> SharedAiSummaryGenerator {
        SharedAiSummaryGenerator {
            @Dependency(\.aiSummaryService) var aiSummaryService
            return aiSummaryService
        }
    }

    /// 建立內建金鑰能力
    ///
    /// - Returns: 讀取 `appConfigurationStore` 的實作
    func makeCredentialReader() -> SharedBuiltInCredentialReader {
        SharedBuiltInCredentialReader(makeStore: {
            @Dependency(\.appConfigurationStore) var appConfigurationStore
            return appConfigurationStore
        })
    }

    /// 建立偏好儲存能力
    ///
    /// - Returns: 讀寫 `userDefaultsStore` 的實作
    func makePreferenceStorage() -> SharedPreferenceStorage {
        SharedPreferenceStorage(
            makeStore: {
                @Dependency(\.userDefaultsStore) var userDefaultsStore
                return userDefaultsStore
            },
            notificationCenter: .default
        )
    }

    /// 建立本機驗證能力
    ///
    /// - Returns: 包住 `biometricAuthService` 的實作
    func makeBiometricAuthenticator() -> SharedBiometricAuthenticator {
        SharedBiometricAuthenticator {
            @Dependency(\.biometricAuthService) var biometricAuthService
            return biometricAuthService
        }
    }

    /// 建立曆法能力
    ///
    /// - Returns: 讀取 `calendar` 依賴的實作
    func makeLedgerCalendarSource() -> SharedLedgerCalendarSource {
        SharedLedgerCalendarSource {
            @Dependency(\.calendar) var calendar
            return calendar
        }
    }

    /// 建立行事曆提醒能力
    ///
    /// - Returns: 包住 `calendarReminderService` 的實作
    func makeCalendarReminderScheduler() -> SharedCalendarReminderScheduler {
        SharedCalendarReminderScheduler {
            @Dependency(\.calendarReminderService) var calendarReminderService
            return calendarReminderService
        }
    }

    /// 建立開啟系統設定頁的能力
    ///
    /// - Returns: 包住 `openSettingsService` 的實作
    func makeSystemSettingsOpener() -> SharedSystemSettingsOpener {
        SharedSystemSettingsOpener {
            @Dependency(\.openSettingsService) var openSettingsService
            return openSettingsService
        }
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
            makeSignificantTimeChanges: {
                @Dependency(\.significantTimeChangeService) var significantTimeChangeService
                return significantTimeChangeService.changes()
            }
        )
    }
}
