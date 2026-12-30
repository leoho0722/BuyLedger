//
//  SettingsServiceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/27.
//

import Foundation
import Testing

@testable import BuyLedger

/// `SettingsService` 的單元測試，涵蓋設定預設值、月度目標讀取、AI 摘要供應商與模型的成對讀寫，以及既有偏好 key 的相容
struct SettingsServiceTests {

    /// 驗證缺少字串偏好時，語言、幣別、供應商與模型使用預設值，月度目標依儲存狀態讀取，並沿用既有的偏好 key
    ///
    /// - Parameter scenario: 月度目標的儲存情境
    @Test(arguments: MonthlyGoalScenario.allCases)
    func load_月度目標缺值或已寫入_回傳設定預設值或目標(scenario: MonthlyGoalScenario) {
        // Given
        let userDefaultsStore = MockUserDefaultsStore()
        userDefaultsStore.hasValueResult = scenario.hasStoredGoal
        if let storedGoal = scenario.storedGoal {
            userDefaultsStore.doubleResult = storedGoal
        }
        let service = SettingsService(userDefaultsStore: userDefaultsStore)

        // When
        let snapshot = service.load()

        // Then
        #expect(snapshot.language == .traditionalChinese)
        #expect(snapshot.defaultCurrency == .twd)
        #expect(snapshot.monthlyProfitGoalTWD == scenario.expectedGoal)
        #expect(snapshot.isAISummaryEnabled == false)
        #expect(snapshot.aiSummaryProvider == .anthropic)
        #expect(snapshot.aiSummaryModel == "claude-sonnet-5-6")
        #expect(snapshot.isBiometricUnlockEnabled == false)
        #expect(snapshot.telemetryConsent == .undecided)
        #expect(
            userDefaultsStore.stringReceivedArguments
                == [
                    "settings.language",
                    "settings.defaultCurrency",
                    "settings.aiSummaryProvider",
                    "settings.telemetryConsent",
                ]
        )
        #expect(userDefaultsStore.hasValueReceivedArguments == ["settings.monthlyProfitGoalTwd"])
        #expect(userDefaultsStore.doubleReceivedArguments == scenario.expectedDoubleReadKeys)
        #expect(
            userDefaultsStore.boolReceivedArguments
                == ["settings.useAiSummary", "settings.isBiometricUnlockEnabled"]
        )
    }

    /// 驗證儲存完整設定快照後讀回相同內容，並以既有的偏好 key 逐項寫入字串、數值與布林值
    @Test
    func save_完整設定快照_儲存後讀回相同設定() {
        // Given
        let userDefaultsStore = MockUserDefaultsStore()
        let service = SettingsService(userDefaultsStore: userDefaultsStore)
        let expected = SettingsSnapshot(
            language: .english,
            defaultCurrency: .jpy,
            monthlyProfitGoalTWD: 120_000,
            isAISummaryEnabled: true,
            aiSummaryProvider: .anthropic,
            aiSummaryModel: "claude-haiku-5-5",
            isBiometricUnlockEnabled: true,
            telemetryConsent: .granted
        )

        // When
        service.save(expected)

        // Then
        let actual = service.load()
        #expect(actual == expected)
        #expect(
            userDefaultsStore.stringSetReceivedArguments.map(\.key)
                == [
                    "settings.language",
                    "settings.defaultCurrency",
                    "settings.aiSummaryProvider",
                    "settings.aiSummaryModel",
                    "settings.telemetryConsent",
                ]
        )
        #expect(
            userDefaultsStore.stringSetReceivedArguments.map(\.value)
                == ["english", "JPY", "anthropic", "claude-haiku-5-5", "granted"]
        )
        #expect(
            userDefaultsStore.doubleSetReceivedArguments.map(\.key)
                == ["settings.monthlyProfitGoalTwd"]
        )
        #expect(userDefaultsStore.doubleSetReceivedArguments.map(\.value) == [120_000.0])
        #expect(
            userDefaultsStore.boolSetReceivedArguments.map(\.key)
                == ["settings.useAiSummary", "settings.isBiometricUnlockEnabled"]
        )
        #expect(userDefaultsStore.boolSetReceivedArguments.map(\.value) == [true, true])
    }

    // spectra-scenario: app-localization / Relaunch restores English
    // spectra-scenario: ai-order-summary / Toggle persists across launches
    // spectra-scenario: ai-order-summary / A toggle saved before an identifier rename is still read
    // spectra-scenario: app-localization / Invalid persisted preference falls back safely
    /// 驗證以既有偏好 key 寫入的各項值載入時能還原為完整的設定快照，語言是不支援的值時只有語言退回正體中文
    ///
    /// - Parameter scenario: 保存的語言偏好與預期讀回的語言
    @Test(arguments: [
        StoredLanguageScenario(storedValue: "english", expectedLanguage: .english),
        StoredLanguageScenario(storedValue: "french", expectedLanguage: .traditionalChinese),
    ])
    func load_既有偏好鍵_還原完整設定快照(scenario: StoredLanguageScenario) {
        // Given
        let userDefaultsStore = MockUserDefaultsStore()
        userDefaultsStore.set(scenario.storedValue, forKey: "settings.language")
        userDefaultsStore.set("USD", forKey: "settings.defaultCurrency")
        userDefaultsStore.set(120_000.0, forKey: "settings.monthlyProfitGoalTwd")
        userDefaultsStore.set(true, forKey: "settings.useAiSummary")
        userDefaultsStore.set("anthropic", forKey: "settings.aiSummaryProvider")
        userDefaultsStore.set("claude-haiku-5-5", forKey: "settings.aiSummaryModel")
        userDefaultsStore.set(true, forKey: "settings.isBiometricUnlockEnabled")
        userDefaultsStore.set("denied", forKey: "settings.telemetryConsent")
        let service = SettingsService(userDefaultsStore: userDefaultsStore)

        // When
        let snapshot = service.load()

        // Then
        #expect(
            snapshot
                == SettingsSnapshot(
                    language: scenario.expectedLanguage,
                    defaultCurrency: .usd,
                    monthlyProfitGoalTWD: 120_000,
                    isAISummaryEnabled: true,
                    aiSummaryProvider: .anthropic,
                    aiSummaryModel: "claude-haiku-5-5",
                    isBiometricUnlockEnabled: true,
                    telemetryConsent: .denied
                )
        )
        #expect(
            userDefaultsStore.stringReceivedArguments
                == [
                    "settings.language",
                    "settings.defaultCurrency",
                    "settings.aiSummaryProvider",
                    "settings.aiSummaryModel",
                    "settings.telemetryConsent",
                ]
        )
        #expect(userDefaultsStore.hasValueReceivedArguments == ["settings.monthlyProfitGoalTwd"])
        #expect(userDefaultsStore.doubleReceivedArguments == ["settings.monthlyProfitGoalTwd"])
        #expect(
            userDefaultsStore.boolReceivedArguments
                == ["settings.useAiSummary", "settings.isBiometricUnlockEnabled"]
        )
    }

    /// 驗證已存供應商能辨識時讀取該供應商的模型，沒有存過或無法辨識時回到預設供應商與預設模型，且不讀取已存的舊模型
    ///
    /// - Parameter scenario: 已存供應商與已存模型的組合
    @Test(arguments: AISummaryStoredScenario.allCases)
    func load_已存供應商與模型的各種組合_依規則還原供應商與模型(scenario: AISummaryStoredScenario) {
        // Given
        let userDefaultsStore = MockUserDefaultsStore()
        if let storedProvider = scenario.storedProvider {
            userDefaultsStore.set(storedProvider, forKey: "settings.aiSummaryProvider")
        }
        if let storedModel = scenario.storedModel {
            userDefaultsStore.set(storedModel, forKey: "settings.aiSummaryModel")
        }
        let service = SettingsService(userDefaultsStore: userDefaultsStore)

        // When
        let snapshot = service.load()

        // Then
        #expect(snapshot.aiSummaryProvider == .anthropic)
        #expect(snapshot.aiSummaryModel == scenario.expectedModel)
        #expect(userDefaultsStore.stringReceivedArguments == scenario.expectedStringReadKeys)
    }

    /// 驗證儲存供應商與模型後，供應商寫入偏好 key，模型等於預設時寫入空字串，否則寫入模型名稱
    ///
    /// - Parameter scenario: 儲存的模型情境
    @Test(arguments: [
        AISummarySaveScenario(model: "claude-sonnet-5-6", expectedStoredModel: ""),
        AISummarySaveScenario(
            model: "claude-haiku-5-5",
            expectedStoredModel: "claude-haiku-5-5"
        ),
    ])
    func save_供應商與模型_依是否為預設模型寫入偏好值(scenario: AISummarySaveScenario) {
        // Given
        let userDefaultsStore = MockUserDefaultsStore()
        let service = SettingsService(userDefaultsStore: userDefaultsStore)
        let snapshot = SettingsSnapshot(
            language: .english,
            defaultCurrency: .jpy,
            monthlyProfitGoalTWD: 80_000,
            isAISummaryEnabled: false,
            aiSummaryProvider: .anthropic,
            aiSummaryModel: scenario.model,
            isBiometricUnlockEnabled: false,
            telemetryConsent: .undecided
        )

        // When
        service.save(snapshot)

        // Then
        #expect(
            userDefaultsStore.stringSetReceivedArguments.map(\.key)
                == [
                    "settings.language",
                    "settings.defaultCurrency",
                    "settings.aiSummaryProvider",
                    "settings.aiSummaryModel",
                    "settings.telemetryConsent",
                ]
        )
        #expect(
            userDefaultsStore.stringSetReceivedArguments.map(\.value)
                == ["english", "JPY", "anthropic", scenario.expectedStoredModel, "undecided"]
        )
    }
}

// MARK: - Nested Types

extension SettingsServiceTests {

    /// 月度目標缺值與已寫入數值的讀取情境
    struct MonthlyGoalScenario: Sendable {

        /// 尚未寫入、已寫入零與已寫入 120,000 三種情境
        static let allCases: [MonthlyGoalScenario] = [
            Self(storedGoal: nil, expectedGoal: 80_000, expectedDoubleReadKeys: []),
            Self(
                storedGoal: 0,
                expectedGoal: 0,
                expectedDoubleReadKeys: ["settings.monthlyProfitGoalTwd"]
            ),
            Self(
                storedGoal: 120_000,
                expectedGoal: 120_000,
                expectedDoubleReadKeys: ["settings.monthlyProfitGoalTwd"]
            ),
        ]

        /// 預先設定的月度目標；`nil` 代表未寫入
        let storedGoal: Double?

        /// 此情境預期讀回的月度目標
        let expectedGoal: Decimal

        /// 此情境預期讀取的月度目標 key
        let expectedDoubleReadKeys: [String]

        /// 月度目標是否已有儲存值
        var hasStoredGoal: Bool {
            storedGoal != nil
        }
    }

    /// 儲存供應商與模型的情境，模型是否等於供應商預設模型決定寫入的值
    struct AISummarySaveScenario: Sendable {

        /// 儲存的模型名稱
        let model: String

        /// 此情境預期寫入 `settings.aiSummaryModel` 的值；空字串代表跟隨供應商預設
        let expectedStoredModel: String
    }

    /// 保存的語言偏好情境
    struct StoredLanguageScenario: Sendable {

        /// 預先寫入 `settings.language` 的值
        let storedValue: String

        /// 此情境預期讀回的語言
        let expectedLanguage: AppLanguage
    }

    /// 已存的 AI 摘要供應商與模型組合
    struct AISummaryStoredScenario: CustomTestStringConvertible, Sendable {

        /// 所有要驗證的組合
        static let allCases: [AISummaryStoredScenario] = [
            Self(
                testDescription: "供應商與模型都沒有寫過",
                storedProvider: nil,
                storedModel: nil,
                expectedModel: "claude-sonnet-5-6",
                expectedStringReadKeys: readKeysWithoutModel
            ),
            Self(
                testDescription: "沒有寫過供應商，只留有舊的模型名稱",
                storedProvider: nil,
                storedModel: "gemma4:31b-cloud",
                expectedModel: "claude-sonnet-5-6",
                expectedStringReadKeys: readKeysWithoutModel
            ),
            Self(
                testDescription: "供應商為 anthropic，模型為使用者選擇的 claude-haiku-5-5",
                storedProvider: "anthropic",
                storedModel: "claude-haiku-5-5",
                expectedModel: "claude-haiku-5-5",
                expectedStringReadKeys: readKeysWithModel
            ),
            Self(
                testDescription: "供應商為 anthropic，模型是空字串",
                storedProvider: "anthropic",
                storedModel: "",
                expectedModel: "claude-sonnet-5-6",
                expectedStringReadKeys: readKeysWithModel
            ),
            Self(
                testDescription: "供應商是已下架而無法辨識的 retired-provider",
                storedProvider: "retired-provider",
                storedModel: "some-model",
                expectedModel: "claude-sonnet-5-6",
                expectedStringReadKeys: readKeysWithoutModel
            ),
        ]

        /// 供應商可以辨識時依序讀取的字串偏好 key
        private static let readKeysWithModel = [
            "settings.language",
            "settings.defaultCurrency",
            "settings.aiSummaryProvider",
            "settings.aiSummaryModel",
            "settings.telemetryConsent",
        ]

        /// 沒有可以辨識的供應商時依序讀取的字串偏好 key，不讀取模型
        private static let readKeysWithoutModel = [
            "settings.language",
            "settings.defaultCurrency",
            "settings.aiSummaryProvider",
            "settings.telemetryConsent",
        ]

        /// 顯示在測試結果裡的情境名稱
        let testDescription: String

        /// 預先寫入的供應商偏好值；`nil` 代表沒有寫過
        let storedProvider: String?

        /// 預先寫入的模型偏好值；`nil` 代表沒有寫過
        let storedModel: String?

        /// 此情境預期讀回的模型名稱
        let expectedModel: String

        /// 此情境預期依序讀取的字串偏好 key
        let expectedStringReadKeys: [String]
    }
}
