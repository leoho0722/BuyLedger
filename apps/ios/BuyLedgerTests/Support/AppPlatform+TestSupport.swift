//
//  AppPlatform+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

@testable import BuyLedger

// MARK: - Computed Properties

extension AppPlatform {

    /// 每個功能都沒有指定的一組，測試複製之後只換掉用到的功能，其他的被呼叫就讓測試失敗
    ///
    /// 曆法是固定的 UTC 西曆，語系是台灣的正體中文，時鐘停在起點、由測試推進
    static var unset: Self {
        Self(
            now: UnsetOperation(name: "AppPlatform.now").returning(TestEnvironment().fixedNow),
            fixedTime: nil,
            calendar: TestEnvironment().fixedCalendar(),
            locale: Locale(identifier: "zh_Hant_TW"),
            makeUUID: UnsetOperation(name: "AppPlatform.makeUUID").returning(UUID(0)),
            clock: ManualClock(),
            appVersion: "1.0 (1)",
            migrationFileLocations: MigrationFileLocations(
                rootDirectory: .temporaryDirectory.appending(path: "AppPlatform-unset")
            ),
            userDefaultsStore: UnsetUserDefaultsStore(),
            credentialStore: UnsetCredentialStore(),
            settingsService: .unset,
            firebaseSetupClient: .unset,
            telemetryService: .unset,
            crashDiagnosticsClient: .unset,
            biometricAuthService: .unset,
            calendarReminderService: .unset,
            openSettingsService: .unset,
            significantTimeChangeService: .unset,
            backendClient: .unset,
            exchangeRateService: .unset,
            aiSummaryService: .unset,
            makeCurrencyMetadataService: UnsetOperation(
                name: "AppPlatform.makeCurrencyMetadataService"
            ).returning(.unset)
        )
    }
}
