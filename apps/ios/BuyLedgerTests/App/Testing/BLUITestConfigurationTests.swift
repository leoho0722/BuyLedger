//
//  BLUITestConfigurationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/7/24.
//

import Foundation
import Testing

@testable import BuyLedger

#if DEBUG

/// `BLUITestConfiguration` 的單元測試，涵蓋 UI 測試啟動參數的解析
struct BLUITestConfigurationTests {

    /// 驗證帶入開團寫入失敗旗標時，設定要求開團寫入失敗
    @Test
    func init_帶開團寫入失敗旗標_啟用寫入失敗() {
        // Given
        let arguments = ["-BLUITest", "-BLUITestCampaignWriteFailure"]

        // When
        let configuration = BLUITestConfiguration(arguments: arguments)

        // Then
        #expect(configuration.shouldFailCampaignWrites == true)
    }

    /// 驗證未帶開團寫入失敗旗標時，開團寫入維持正常、不設定失敗
    @Test
    func init_未帶開團寫入失敗旗標_不啟用寫入失敗() {
        // Given
        let arguments = ["-BLUITest"]

        // When
        let configuration = BLUITestConfiguration(arguments: arguments)

        // Then
        #expect(configuration.shouldFailCampaignWrites == false)
    }

    /// 驗證兩種資料庫的遷移檔案都不在正式位置，而且彼此不同
    @Test
    func migrationFileLocations_各資料庫模式_不使用正式位置() {
        // Given
        let modes = BLUITestPersistenceMode.allCases.map(\.rawValue)

        // When
        let locations = modes.map { mode in
            BLUITestConfiguration(arguments: ["-BLUITest", "-BLUITestPersistence", mode])
                .migrationFileLocations.rootDirectory
        }

        // Then
        #expect(Set(locations + [.applicationSupportDirectory]).count == 3)
    }

    // spectra-scenario: ui-test-launch-harness / A default UI test launch goes straight to the main content
    /// 驗證沒有帶設定旗標時，啟動時的使用者設定是預設值，並記為不同意收集紀錄，不會先看到同意頁
    @Test
    func initialSettings_沒有帶設定旗標_使用預設值而且不同意收集() {
        // Given
        let configuration = BLUITestConfiguration(arguments: ["-BLUITest"])
        var expected = SettingsSnapshot()
        expected.telemetryConsent = .denied

        // When
        let settings = configuration.initialSettings

        // Then
        #expect(settings == expected)
        #expect(!configuration.shouldShowTelemetryConsent)
    }

    /// 驗證要顯示同意頁時，沒有選過就維持還沒選擇，選過就沿用，其他設定照啟動參數
    ///
    /// - Parameter stored: 上一次啟動留下的選擇
    @Test(
        "要顯示同意頁時沿用上一次啟動的選擇",
        arguments: [TelemetryConsent.undecided, .granted, .denied]
    )
    func settings_要顯示同意頁_沿用上一次的選擇(stored: TelemetryConsent) {
        // Given
        let configuration = BLUITestConfiguration(
            arguments: ["-BLUITest", "-BLUITestOnboarding", "-BLUITestLanguage", "english"]
        )
        var previous = SettingsSnapshot()
        previous.defaultCurrency = .jpy
        previous.telemetryConsent = stored
        var expected = SettingsSnapshot()
        expected.language = .english
        expected.telemetryConsent = stored

        // When
        let settings = configuration.settings(replacing: previous)

        // Then
        #expect(settings == expected)
    }

    /// 驗證設定旗標各自改變一項使用者設定，其他項目維持預設值
    @Test
    func initialSettings_帶設定旗標_改變指定的項目() {
        // Given
        let configuration = BLUITestConfiguration(
            arguments: [
                "-BLUITest",
                "-BLUITestLanguage", "english",
                "-BLUITestDefaultCurrency", "JPY",
                "-BLUITestMonthlyGoal", "50000",
                "-BLUITestAISummary",
                "-BLUITestAppLockEnabled",
            ]
        )
        var expected = SettingsSnapshot()
        expected.telemetryConsent = .denied
        expected.language = .english
        expected.defaultCurrency = .jpy
        expected.monthlyProfitGoalTWD = 50_000
        expected.isAISummaryEnabled = true
        expected.isAppLockEnabled = true

        // When
        let settings = configuration.initialSettings

        // Then
        #expect(settings == expected)
    }

    /// 驗證帶入保留動畫旗標時，設定要求保留 UIView 動畫
    @Test
    func init_帶保留動畫旗標_保留動畫() {
        // Given
        let arguments = ["-BLUITest", "-BLUITestKeepViewAnimations"]

        // When
        let configuration = BLUITestConfiguration(arguments: arguments)

        // Then
        #expect(configuration.shouldKeepViewAnimations == true)
    }

    /// 驗證只帶測試旗標時，設定不要求保留 UIView 動畫
    @Test
    func init_未帶保留動畫旗標_不保留動畫() {
        // Given
        let arguments = ["-BLUITest"]

        // When
        let configuration = BLUITestConfiguration(arguments: arguments)

        // Then
        #expect(configuration.shouldKeepViewAnimations == false)
    }

    /// 驗證只有 UI 測試而且沒有指定資料遷移時，種子資料直接寫進共用資料庫；一般啟動不寫種子資料
    ///
    /// - Parameters:
    ///   - arguments: App 啟動參數
    ///   - expected: 預期是否直接寫進共用資料庫
    @Test(
        "只有沒有指定資料遷移的 UI 測試直接寫進共用資料庫",
        arguments: [
            ([], false),
            (["-BLUITestMigration", "switched"], false),
            (["-BLUITest"], true),
            (["-BLUITest", "-BLUITestMigration", "switched"], false),
            (["-BLUITest", "-BLUITestMigration", "notSwitched"], false),
            (["-BLUITest", "-BLUITestMigration", "newInstallation"], false),
        ] as [([String], Bool)]
    )
    func shouldSeedSharedDatabase_各種啟動_只有沒指定遷移的UI測試直接寫入(
        arguments: [String],
        expected: Bool
    ) {
        // Given
        let configuration = BLUITestConfiguration(arguments: arguments)

        // When
        let shouldSeedSharedDatabase = configuration.shouldSeedSharedDatabase

        // Then
        #expect(shouldSeedSharedDatabase == expected)
    }

    /// 驗證沒有任何啟動參數時，UI 測試停用，其餘設定皆為預設值
    @Test
    func init_空啟動參數_停用測試並保留預設值() {
        // Given
        let arguments: [String] = []
        let expectedReferenceDate = Date(timeIntervalSince1970: 1_777_507_200)

        // When
        let configuration = BLUITestConfiguration(arguments: arguments)

        // Then
        #expect(configuration.isEnabled == false)
        #expect(configuration.seedProfile == .empty)
        #expect(configuration.referenceDate == expectedReferenceDate)
        #expect(configuration.language == nil)
        #expect(configuration.calendarAccess == .granted)
        #expect(configuration.loadFailure == nil)
        #expect(configuration.readDelay == nil)
        #expect(configuration.shouldFailLookupWrites == false)
        #expect(configuration.shouldFailCampaignWrites == false)
        #expect(configuration.defaultCurrencyCode == nil)
        #expect(configuration.monthlyProfitGoalTWD == nil)
        #expect(configuration.shouldUseAISummary == false)
        #expect(configuration.hasOwnAIKey == false)
        #expect(configuration.isAppLockEnabled == false)
        #expect(configuration.shouldShowTelemetryConsent == false)
        #expect(configuration.biometricScenario == BLUITestBiometricScenario(result: .success))
        #expect(configuration.persistenceMode == .inMemory)
        #expect(configuration.shouldResetPersistentStore == false)
        #expect(configuration.migration == nil)
        #expect(configuration.shouldSeedSharedDatabase == false)
        #expect(configuration.shouldKeepViewAnimations == false)
    }

    // spectra-scenario: ui-test-launch-harness / UI test launch activates the harness
    /// 驗證啟動參數含執行檔路徑與 `-BLUITest` 時，啟用 UI 測試設定
    @Test
    func init_帶測試旗標_啟用測試設定() {
        // Given
        let arguments = ["/path/to/App", "-BLUITest"]

        // When
        let configuration = BLUITestConfiguration(arguments: arguments)

        // Then
        #expect(configuration.isEnabled)
    }

    /// 驗證未提供參考時間時，預設參考時間為 2026 年 4 月 30 日 UTC 午夜
    @Test
    func init_未提供時間覆寫_參考時間為四月底午夜() {
        // Given
        let expectedReferenceDate = Date(timeIntervalSince1970: 1_777_507_200)

        // When
        let referenceDate = BLUITestConfiguration(arguments: ["-BLUITest"]).referenceDate

        // Then
        #expect(referenceDate == expectedReferenceDate)
    }

    /// 驗證提供全部有效旗標值時，種子、時間、語言與各項覆寫都套用
    @Test
    func init_提供有效旗標值_解析全部設定() {
        // Given
        let arguments = [
            "-BLUITest",
            "-BLUITestSeed",
            "campaignsWithOrders",
            "-BLUITestNow",
            "2026-01-15T08:30:00Z",
            "-BLUITestLanguage",
            "english",
            "-BLUITestCalendarAccess",
            "denied",
            "-BLUITestLoadFailure",
            "ordersFirstReadOnly",
            "-BLUITestLookupWriteFailure",
            "-BLUITestDefaultCurrency",
            "JPY",
            "-BLUITestMonthlyGoal",
            "80000",
            "-BLUITestMigration",
            "notSwitched",
            "-BLUITestKeepViewAnimations",
        ]
        let expectedReferenceDate = Date(timeIntervalSince1970: 1_768_465_800)

        // When
        let configuration = BLUITestConfiguration(arguments: arguments)

        // Then
        #expect(configuration.isEnabled)
        #expect(configuration.seedProfile == .campaignsWithOrders)
        #expect(configuration.referenceDate == expectedReferenceDate)
        #expect(configuration.language == .english)
        #expect(configuration.calendarAccess == .denied)
        #expect(
            configuration.loadFailure
                == BLUITestLoadFailure(target: .orders, isFirstReadOnly: true, isDelayed: true)
        )
        #expect(configuration.shouldFailLookupWrites)
        #expect(configuration.defaultCurrencyCode == "JPY")
        #expect(configuration.monthlyProfitGoalTWD == 80_000)
        #expect(configuration.migration == .notSwitched)
        #expect(configuration.persistenceMode == .persistent)
        #expect(configuration.shouldKeepViewAnimations)
    }

    /// 驗證只有要匯入與切換的啟動，裝置上才有等著匯入的 SwiftData
    ///
    /// - Parameters:
    ///   - arguments: 接在測試旗標之後的啟動參數
    ///   - expected: 預期裝置上是否有 SwiftData
    @Test(
        "只有要匯入與切換的啟動才有 SwiftData",
        arguments: [
            ([], false),
            (["-BLUITestMigration", "switched"], true),
            (["-BLUITestMigration", "notSwitched"], true),
            (["-BLUITestMigration", "newInstallation"], false),
        ] as [([String], Bool)]
    )
    func hasLegacyStore_各種啟動_只有要匯入時才有(arguments: [String], expected: Bool) {
        // Given
        let configuration = BLUITestConfiguration(arguments: ["-BLUITest"] + arguments)

        // When
        let hasLegacyStore = configuration.hasLegacyStore

        // Then
        #expect(hasLegacyStore == expected)
    }

    // spectra-scenario: ui-test-launch-harness / A new installation ignores the profile
    /// 驗證第一次安裝的啟動忽略種子，其他啟動使用指定的種子
    ///
    /// - Parameters:
    ///   - migration: 資料遷移從哪一種狀況開始
    ///   - expected: 預期的種子資料組合
    @Test(
        "第一次安裝的啟動沒有種子",
        arguments: [
            ("switched", .minimalOrders),
            ("notSwitched", .minimalOrders),
            ("newInstallation", .empty),
        ] as [(String, BLUITestSeedProfile)]
    )
    func seedProfile_各種遷移_第一次安裝忽略種子(migration: String, expected: BLUITestSeedProfile) {
        // Given
        let configuration = BLUITestConfiguration(
            arguments: [
                "-BLUITest", "-BLUITestSeed", "minimalOrders", "-BLUITestMigration", migration,
            ]
        )

        // When
        let seedProfile = configuration.seedProfile

        // Then
        #expect(seedProfile == expected)
    }

    /// 驗證切換要中止時一律使用檔案資料庫，其他啟動照參數指定
    ///
    /// - Parameters:
    ///   - arguments: 接在測試旗標之後的啟動參數
    ///   - expected: 預期的儲存方式
    @Test(
        "切換要中止時一律使用檔案資料庫",
        arguments: [
            ([], .inMemory),
            (["-BLUITestPersistence", "persistent"], .persistent),
            (["-BLUITestMigration", "switched"], .inMemory),
            (["-BLUITestMigration", "notSwitched"], .persistent),
            (["-BLUITestMigration", "newInstallation"], .inMemory),
            (
                ["-BLUITestPersistence", "inMemory", "-BLUITestMigration", "notSwitched"],
                .persistent
            ),
        ] as [([String], BLUITestPersistenceMode)]
    )
    func persistenceMode_各種啟動_切換要中止時一律是檔案(
        arguments: [String],
        expected: BLUITestPersistenceMode
    ) {
        // Given
        let configuration = BLUITestConfiguration(arguments: ["-BLUITest"] + arguments)

        // When
        let persistenceMode = configuration.persistenceMode

        // Then
        #expect(persistenceMode == expected)
    }

    /// 驗證只有使用檔案資料庫並匯入與切換的 UI 測試能讓共用資料庫打不開，其他啟動忽略這個參數
    ///
    /// - Parameters:
    ///   - arguments: App 啟動參數，不含讓共用資料庫打不開的參數
    ///   - expected: 帶上這個參數時預期是否生效
    @Test(
        "只有檔案資料庫並要切換時能讓共用資料庫打不開",
        arguments: [
            ([], false),
            (["-BLUITest"], false),
            (["-BLUITest", "-BLUITestMigration", "switched"], false),
            (["-BLUITest", "-BLUITestPersistence", "persistent"], false),
            (["-BLUITest", "-BLUITestMigration", "notSwitched"], false),
            (
                [
                    "-BLUITest", "-BLUITestPersistence", "persistent",
                    "-BLUITestMigration", "switched",
                ],
                true
            ),
        ] as [([String], Bool)]
    )
    func shouldDamageSharedDatabase_各種啟動_只在檔案資料庫並切換時生效(
        arguments: [String],
        expected: Bool
    ) {
        // Given
        let damagingConfiguration = BLUITestConfiguration(
            arguments: arguments + ["-BLUITestDamageSharedDatabase"]
        )

        // When
        let configuration = BLUITestConfiguration(arguments: arguments)

        // Then
        #expect(damagingConfiguration.shouldDamageSharedDatabase == expected)
        #expect(!configuration.shouldDamageSharedDatabase)
    }

    /// 驗證沒有要求重設、切換中止或第一次安裝的重新啟動，才沿用上一次啟動留下的遷移檔案
    ///
    /// - Parameters:
    ///   - arguments: App 啟動參數
    ///   - isRemoved: 預期是否清除
    @Test(
        arguments: [
            (["-BLUITest"], true),
            (["-BLUITest", "-BLUITestPersistence", "persistent"], false),
            (
                [
                    "-BLUITest", "-BLUITestPersistence", "persistent",
                    "-BLUITestResetPersistentStore",
                ],
                true
            ),
            (
                [
                    "-BLUITest", "-BLUITestPersistence", "persistent",
                    "-BLUITestMigration", "notSwitched",
                ],
                true
            ),
            (
                [
                    "-BLUITest", "-BLUITestPersistence", "persistent",
                    "-BLUITestMigration", "newInstallation",
                ],
                true
            ),
            (
                [
                    "-BLUITest", "-BLUITestPersistence", "persistent",
                    "-BLUITestMigration", "switched",
                ],
                false
            ),
        ] as [([String], Bool)]
    )
    func shouldRemoveMigrationFiles_各種啟動_只在沒有要求從頭開始時沿用(
        arguments: [String],
        isRemoved: Bool
    ) {
        // Given
        let configuration = BLUITestConfiguration(arguments: arguments)

        // When
        let shouldRemoveMigrationFiles = configuration.shouldRemoveMigrationFiles

        // Then
        #expect(shouldRemoveMigrationFiles == isRemoved)
    }

    /// 驗證 ISO8601 參考時間含小數秒時，解析結果保留小數秒
    @Test
    func init_參考時間含小數秒_保留小數秒() {
        // Given
        let arguments = ["-BLUITestNow", "2026-01-15T08:30:00.250Z"]
        let expectedReferenceDate = Date(timeIntervalSince1970: 1_768_465_800.25)

        // When
        let configuration = BLUITestConfiguration(arguments: arguments)

        // Then
        #expect(configuration.referenceDate == expectedReferenceDate)
    }

    /// 驗證明確指定不模擬載入失敗時，讀取維持正常
    @Test
    func init_明確指定無載入失敗_保留正常讀取() {
        // Given
        let arguments = ["-BLUITestLoadFailure", "none"]

        // When
        let configuration = BLUITestConfiguration(arguments: arguments)

        // Then
        #expect(configuration.loadFailure == nil)
    }

    // spectra-scenario: ui-test-launch-harness / The read delay comes from the launch options
    // spectra-scenario: ui-test-launch-harness / The read delay comes from the launch options / launch arguments for a delayed read
    /// 驗證訂單每次失敗、訂單只有第一次失敗與匯率的延遲各自採用啟動參數指定的秒數
    ///
    /// - Parameter scenario: 延遲情境、秒數字串與字面值指定的預期延遲
    @Test(arguments: [
        ReadDelayCase(
            loadFailure: "ordersDelayed",
            readDelaySeconds: "8",
            expectedReadDelay: .seconds(8)
        ),
        ReadDelayCase(
            loadFailure: "ordersFirstReadOnly",
            readDelaySeconds: "20",
            expectedReadDelay: .seconds(20)
        ),
        ReadDelayCase(
            loadFailure: "exchangeRatesDelayed",
            readDelaySeconds: "12",
            expectedReadDelay: .seconds(12)
        ),
    ])
    func init_延遲情境提供正整數秒數_採用指定延遲(scenario: ReadDelayCase) {
        // Given
        let arguments = [
            "-BLUITest",
            "-BLUITestLoadFailure",
            scenario.loadFailure,
            "-BLUITestReadDelaySeconds",
            scenario.readDelaySeconds,
        ]

        // When
        let configuration = BLUITestConfiguration(arguments: arguments)

        // Then
        #expect(configuration.readDelay == scenario.expectedReadDelay)
    }

    /// 驗證只有日期的參考時間解析為當日 UTC 午夜
    @Test
    func init_參考時間只有日期_解析為午夜() {
        // Given
        let arguments = ["-BLUITestNow", "2026-01-15"]
        let expectedReferenceDate = Date(timeIntervalSince1970: 1_768_435_200)

        // When
        let configuration = BLUITestConfiguration(arguments: arguments)

        // Then
        #expect(configuration.referenceDate == expectedReferenceDate)
    }

    /// 驗證小寫或前後帶空白的幣別代號，會正規化為大寫的三碼代號
    ///
    /// - Parameter rawCode: 小寫或帶空白的幣別代號
    @Test(arguments: ["twd", " twd \n"])
    func init_幣別小寫或含空白_正規化為大寫(rawCode: String) {
        // Given
        let arguments = ["-BLUITestDefaultCurrency", rawCode]

        // When
        let configuration = BLUITestConfiguration(arguments: arguments)

        // Then
        #expect(configuration.defaultCurrencyCode == "TWD")
    }

    /// 驗證帶入主檔寫入失敗旗標時，設定要求主檔寫入失敗
    @Test
    func init_帶主檔寫入失敗旗標_啟用寫入失敗() {
        // Given
        let arguments = ["-BLUITestLookupWriteFailure"]

        // When
        let configuration = BLUITestConfiguration(arguments: arguments)

        // Then
        #expect(configuration.shouldFailLookupWrites)
    }
}

// MARK: - Nested Types

extension BLUITestConfigurationTests {

    /// 延遲讀取的啟動參數與預期時長
    struct ReadDelayCase: Sendable {

        /// 傳進 `-BLUITestLoadFailure` 的延遲失敗情境
        let loadFailure: String

        /// 傳進 `-BLUITestReadDelaySeconds` 的秒數字串
        let readDelaySeconds: String

        /// 以字面值指定的預期等待時長
        let expectedReadDelay: Duration
    }
}

#endif
