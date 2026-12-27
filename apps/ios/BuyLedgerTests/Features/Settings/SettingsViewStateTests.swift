//
//  SettingsViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `SettingsViewState` 的單元測試，涵蓋共用狀態的對映、說明文字與焦點規則
@MainActor
struct SettingsViewStateTests {

    // MARK: - Properties

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 測試使用的讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "設定頁", record: { faults.append($0) })
    }

    /// 驗證設定頁狀態的每個欄位都對映到畫面值，月度目標由字串轉成 `Decimal`
    @Test("設定頁狀態的每個欄位逐一對映")
    func init_設定頁狀態_欄位逐一對映() {
        // Given
        let menu = SharedCapabilities.AiModelMenu(
            providers: [
                SharedCapabilities.AiMenuProvider(
                    id: "anthropic",
                    defaultModel: "claude-sonnet-5-6",
                    models: [
                        SharedCapabilities.AiMenuModel(
                            id: "claude-sonnet-5-6",
                            name: "Claude Sonnet 5.6"
                        ),
                        SharedCapabilities.AiMenuModel(
                            id: "claude-haiku-5-5",
                            name: "Claude Haiku 5.5"
                        ),
                    ]
                ),
            ]
        )
        let state = SharedPresentation.settings.SettingsState(
            preferences: SharedCapabilities.Preferences(
                language: .ENGLISH,
                defaultCurrencyCode: "USD",
                monthlyProfitGoalTwd: "12345.67",
                isAiSummaryEnabled: true,
                aiSummaryProviderId: "anthropic",
                aiSummaryModel: "claude-haiku-5-5",
                isBiometricUnlockEnabled: true,
                telemetryConsent: .GRANTED
            ),
            availableCurrencyCodes: ["AUD", "TWD", "USD"],
            biometryKind: .FACE,
            alert: nil,
            appVersion: "1.7.0 (312)",
            showsMigrationStatusEntry: false,
            aiModelMenu: menu,
            isAiModelMenuLoading: false,
            allowsCustomAiModel: true,
            aiKeySource: .OWN,
            aiKeyEditor: SharedPresentation.settings.AiKeyEditor(
                isConfirmingClear: true,
                operation: nil,
                failure: nil
            )
        )

        // When
        let viewState = SettingsViewState(state, reader: .failingOnUnreadable)

        // Then
        #expect(
            viewState == SettingsViewState(
                language: .english,
                isAISummaryEnabled: true,
                aiSummaryProviderName: "Anthropic",
                aiModel: SettingsViewState.AIModel(
                    id: "claude-haiku-5-5",
                    name: "Claude Haiku 5.5"
                ),
                aiModelOptions: .available([
                    SettingsViewState.AIModel(id: "claude-sonnet-5-6", name: "Claude Sonnet 5.6"),
                    SettingsViewState.AIModel(id: "claude-haiku-5-5", name: "Claude Haiku 5.5"),
                ]),
                allowsCustomAIModel: true,
                aiKeySource: .own,
                aiKeyEditor: SettingsViewState.AIKeyEditor(
                    providerName: "Anthropic",
                    hasOwnKey: true,
                    isConfirmingClear: true,
                    isWriting: false,
                    problem: nil
                ),
                defaultCurrency: .usd,
                availableCurrencies: [CurrencyCode(rawValue: "AUD"), .twd, .usd],
                monthlyProfitGoalTWD: .literal("12345.67"),
                isBiometricUnlockEnabled: true,
                isTelemetryAllowed: true,
                biometryType: .faceID,
                alert: nil,
                appVersion: "1.7.0 (312)",
                showsMigrationStatusEntry: false
            )
        )
    }

    // spectra-scenario: telemetry-transparency / The setting names the recipient before it is turned on
    /// 驗證從未開啟 AI 總結時開關是關閉的，下方的說明以兩種語言寫明供應商、傳出的欄位與不含的內容
    ///
    /// - Parameters:
    ///   - language: 顯示的語言
    ///   - sent: 說明要列出的供應商與欄位
    ///   - excluded: 說明要列為不含的內容
    @Test(
        "開啟 AI 總結之前就寫明傳給誰、傳出什麼",
        arguments: [
            (
                .traditionalChinese,
                ["Anthropic", "類別", "品名", "數量", "單價", "幣別"],
                "不含客戶姓名、備註和照片"
            ),
            (
                .english,
                ["Anthropic", "category", "product name", "quantity", "unit price", "currency"],
                "customer names, notes, and photos are not included"
            ),
        ] as [(AppLanguage, [String], String)]
    )
    func aiSummaryDisclosure_從未開啟_寫明供應商與欄位(
        language: AppLanguage,
        sent: [String],
        excluded: String
    ) {
        // Given
        let viewState = SettingsViewState(makeState(), reader: .failingOnUnreadable)

        // When
        let message = language.resolve(viewState.aiSummaryDisclosure)

        // Then
        #expect(!viewState.isAISummaryEnabled)
        #expect(sent.filter { !message.contains($0) } == [])
        #expect(message.contains(excluded))
    }

    /// 驗證只有同意時收集紀錄的開關是開的，還沒選擇和不同意都是關的
    ///
    /// - Parameters:
    ///   - consent: 保存的選擇
    ///   - expected: 預期開關是否開啟
    @Test(
        "只有同意時收集紀錄的開關是開的",
        arguments: [
            (.undecided, false), (.granted, true), (.denied, false),
        ] as [(TelemetryConsent, Bool)]
    )
    func init_各種收集紀錄的選擇_只有同意時開啟(
        consent: TelemetryConsent,
        expected: Bool
    ) {
        // Given
        let state = makeState(telemetryConsent: consent.shared)

        // When
        let viewState = SettingsViewState(state, reader: .failingOnUnreadable)

        // Then
        #expect(viewState.isTelemetryAllowed == expected)
    }

    // spectra-scenario: ai-order-summary / The menu has never been received
    /// 驗證還沒有收到選單時，正在取得與取得失敗各對映成一種狀態，兩者都沒有可選擇的模型，但仍顯示目前的模型
    @Test("沒有模型選單時分成載入中與無法取得")
    func init_沒有模型選單_分成載入中與無法取得() {
        // Given
        let states = [true, false].map { makeState(isAiModelMenuLoading: $0) }

        // When
        let viewStates = states.map { SettingsViewState($0, reader: .failingOnUnreadable) }

        // Then
        #expect(viewStates.map(\.aiModelOptions) == [.loading, .unavailable])
        #expect(viewStates.allSatisfy { $0.aiModelOptions.models.isEmpty })
        #expect(viewStates.map(\.aiModel.id) == ["claude-sonnet-5-6", "claude-sonnet-5-6"])
    }

    // spectra-scenario: ai-order-summary / A custom model is available only in Debug
    /// 驗證有選單或可以自行輸入時才能進入選擇模型的畫面
    ///
    /// - Parameter scenario: 選單狀態、是否可以自行輸入與預期結果
    @Test("有選單或可以自行輸入時才能選擇模型", arguments: ModelChoiceScenario.examples)
    func canChooseAIModel_各種選單狀態_有選項或可輸入時為真(scenario: ModelChoiceScenario) {
        // Given
        var viewState = SettingsViewState.sample
        viewState.aiModelOptions = scenario.options
        viewState.allowsCustomAIModel = scenario.allowsCustomModel

        // When
        let canChoose = viewState.canChooseAIModel

        // Then
        #expect(canChoose == scenario.expectedResult)
    }

    /// 驗證正在取得選單時，「模型」列朗讀的值除了目前的模型還包含載入中，兩種語言都有翻譯
    ///
    /// - Throws: 載入中卻沒有朗讀的值時丟出錯誤
    @Test("載入中的朗讀值包含模型與載入中")
    func aiModelLoadingDescription_載入中_包含模型與載入中() throws {
        // Given
        let viewState = SettingsViewState(
            makeState(isAiModelMenuLoading: true),
            reader: .failingOnUnreadable
        )

        // When
        let description = try #require(viewState.aiModelLoadingDescription)

        // Then
        #expect(
            AppLanguage.traditionalChinese.resolve(description) == "claude-sonnet-5-6，載入中"
        )
        #expect(AppLanguage.english.resolve(description) == "claude-sonnet-5-6, loading")
    }

    /// 驗證收到選單或無法取得時不念出載入中
    @Test("不是載入中時沒有載入中的朗讀值")
    func aiModelLoadingDescription_不是載入中_為nil() {
        // Given
        let available = SettingsViewState.sample
        let unavailable = SettingsViewState(
            makeState(isAiModelMenuLoading: false),
            reader: .failingOnUnreadable
        )

        // When
        let descriptions = [available, unavailable].map(\.aiModelLoadingDescription)

        // Then
        #expect(descriptions == [nil, nil])
    }

    // spectra-scenario: app-lock / Settings screen names Face ID
    // spectra-scenario: app-lock / Settings screen names Touch ID
    // spectra-scenario: app-lock / Settings screen falls back to a neutral label
    /// 驗證三種辨識類型各對映成 App 的類型，App 鎖定的說明使用對應的本地化鍵
    ///
    /// - Parameter scenario: 辨識類型與預期的說明
    @Test("三種辨識類型各顯示對應的 App 鎖定說明", arguments: BiometryScenario.allCases)
    func init_各辨識類型_顯示對應說明(scenario: BiometryScenario) {
        // Given
        let state = makeState(biometryKind: scenario.sharedKind)

        // When
        let viewState = SettingsViewState(state, reader: .failingOnUnreadable)

        // Then
        #expect(viewState.biometryType == scenario.expectedKind)
        #expect(viewState.protectionDescription.key == scenario.expectedDescriptionKey)
    }

    /// 驗證驗證失敗與裝置不支援各對映成一種說明，沒有說明時不呈現
    @Test("兩種無法啟用的原因各顯示對應的說明")
    func init_各種說明_對映成對應內文() {
        // Given
        let withoutAlert = makeState(alert: nil)
        let authenticationFailed = makeState(alert: .AUTHENTICATION_FAILED)
        let deviceUnsupported = makeState(alert: .DEVICE_UNSUPPORTED)

        // When
        let alerts = [withoutAlert, authenticationFailed, deviceUnsupported].map {
            SettingsViewState($0, reader: .failingOnUnreadable).alert
        }

        // Then
        #expect(alerts == [nil, .authenticationFailed, .deviceUnsupported])
        #expect(
            alerts.map { $0?.message.key } == [
                nil,
                "settings.preference.message.authenticationFailedCancelled",
                "settings.preference.message.deviceCannotCurrently",
            ]
        )
    }

    // spectra-scenario: api-key-handling / The saved value is never shown
    /// 驗證金鑰的來源只對映成使用誰的金鑰，還沒讀完時沒有來源
    @Test("金鑰的來源對映成對應的文字")
    func init_金鑰的來源_對映成對應文字() {
        // Given
        let states = [
            makeState(aiKeySource: nil),
            makeState(aiKeySource: .OWN),
            makeState(aiKeySource: .PROVIDED),
        ]

        // When
        let sources = states.map {
            SettingsViewState($0, reader: .failingOnUnreadable).aiKeySource
        }

        // Then
        #expect(sources == [nil, .own, .provided])
        #expect(
            sources.map { $0?.title.key } == [
                nil,
                "settings.preference.label.ownAiKey",
                "settings.preference.label.providedAiKey",
            ]
        )
    }

    /// 驗證儲存與清除的每種失敗各對映成一段說明，寫入進行中時沒有說明
    ///
    /// - Parameter scenario: 沒有完成的動作、原因與預期的說明
    @Test("自填金鑰的每種失敗各有對應的說明", arguments: KeyProblemScenario.allCases)
    func init_自填金鑰的失敗_對映成對應說明(scenario: KeyProblemScenario) {
        // Given
        let failed = makeState(
            aiKeySource: .PROVIDED,
            aiKeyEditor: SharedPresentation.settings.AiKeyEditor(
                isConfirmingClear: false,
                operation: nil,
                failure: SharedPresentation.settings.AiKeyFailure(
                    operation: scenario.operation,
                    reason: scenario.reason
                )
            )
        )
        let writing = makeState(
            aiKeySource: .PROVIDED,
            aiKeyEditor: SharedPresentation.settings.AiKeyEditor(
                isConfirmingClear: false,
                operation: scenario.operation,
                failure: nil
            )
        )

        // When
        let failedEditor = SettingsViewState(failed, reader: .failingOnUnreadable).aiKeyEditor
        let writingEditor = SettingsViewState(writing, reader: .failingOnUnreadable).aiKeyEditor

        // Then
        #expect(failedEditor?.problem == scenario.expectedProblem)
        #expect(failedEditor?.problem?.message.key == scenario.expectedMessageKey)
        #expect(failedEditor?.isWriting == false)
        #expect(failedEditor?.hasOwnKey == false)
        #expect(writingEditor?.isWriting == true)
        #expect(writingEditor?.problem == nil)
    }

    /// 驗證兩種說明與自填金鑰的 sheet 呈現時都算正在呈現，讓其他提示等它關閉
    @Test("出現無法啟用的說明或自填金鑰的 sheet 時算正在呈現")
    func isPresentingModal_各種呈現_只有沒有時為否() {
        // Given
        let states = [
            makeState(alert: .AUTHENTICATION_FAILED),
            makeState(alert: .DEVICE_UNSUPPORTED),
            makeState(
                aiKeyEditor: SharedPresentation.settings.AiKeyEditor(
                    isConfirmingClear: false,
                    operation: nil,
                    failure: nil
                )
            ),
            makeState(alert: nil),
        ]

        // When
        let results = states.map {
            SettingsViewState($0, reader: .failingOnUnreadable).isPresentingModal
        }

        // Then
        #expect(results == [true, true, true, false])
    }

    /// 驗證月度目標格式錯誤時沒有金額而不是 0，並記一筆只有欄位名稱的紀錄
    @Test("月度目標格式錯誤時沒有金額，紀錄只寫欄位名稱")
    func init_月度目標格式錯誤_沒有金額並只記欄位名稱() {
        // Given
        let state = makeState(monthlyProfitGoalTwd: "1,5")

        // When
        let viewState = SettingsViewState(state, reader: reader)

        // Then
        #expect(viewState.monthlyProfitGoalTWD == nil)
        #expect(faults.events == ["設定頁的欄位讀不懂：monthlyProfitGoalTwd"])
    }

    /// 驗證其他設定改變或出現說明時，月度目標欄維持聚焦
    @Test("其他設定改變時月度目標欄維持聚焦")
    func resolvedFocus_其他設定改變_維持聚焦() {
        // Given
        let previous = SettingsViewState.sample
        var viewState = previous
        viewState.isAISummaryEnabled = true
        viewState.alert = .authenticationFailed

        // When
        let field = viewState.resolvedFocus(from: previous, current: .monthlyGoal)

        // Then
        #expect(field == .monthlyGoal)
    }

    /// 驗證月度目標讀不懂而沒有輸入欄時收起鍵盤
    @Test("月度目標讀不懂時取消聚焦")
    func resolvedFocus_月度目標讀不懂_取消聚焦() {
        // Given
        let previous = SettingsViewState.sample
        var viewState = previous
        viewState.monthlyProfitGoalTWD = nil

        // When
        let field = viewState.resolvedFocus(from: previous, current: .monthlyGoal)

        // Then
        #expect(field == nil)
    }

    /// 驗證開啟自填金鑰的 sheet 時收起月度目標欄的鍵盤
    @Test("開啟自填金鑰的 sheet 時取消聚焦")
    func resolvedFocus_開啟自填金鑰的sheet_取消聚焦() {
        // Given
        let previous = SettingsViewState.sample
        var viewState = previous
        viewState.aiKeyEditor = SettingsViewState.AIKeyEditor(
            providerName: "Anthropic",
            hasOwnKey: false,
            isConfirmingClear: false,
            isWriting: false,
            problem: nil
        )

        // When
        let field = viewState.resolvedFocus(from: previous, current: .monthlyGoal)

        // Then
        #expect(field == nil)
    }
}

// MARK: - Nested Types

extension SettingsViewStateTests {

    /// 一種辨識類型與預期的對映結果
    enum BiometryScenario: CaseIterable, Sendable {

        /// 裝置支援 Face ID
        case faceID

        /// 裝置支援 Touch ID
        case touchID

        /// 裝置沒有可用的生物辨識
        case unavailable
    }

    /// 是否可以選擇模型的一種情況
    struct ModelChoiceScenario: Sendable {

        /// 三種選單狀態在正式版與 Debug 版的結果
        static let examples = [
            Self(options: menu, allowsCustomModel: false, expectedResult: true),
            Self(options: .loading, allowsCustomModel: false, expectedResult: false),
            Self(options: .unavailable, allowsCustomModel: false, expectedResult: false),
            Self(options: menu, allowsCustomModel: true, expectedResult: true),
            Self(options: .loading, allowsCustomModel: true, expectedResult: true),
            Self(options: .unavailable, allowsCustomModel: true, expectedResult: true),
        ]

        /// 只有一個模型的選單
        private static let menu = SettingsViewState.AIModelOptions.available([
            SettingsViewState.AIModel(id: "claude-sonnet-5-6", name: "Claude Sonnet 5.6"),
        ])

        /// 可以選擇的模型
        let options: SettingsViewState.AIModelOptions

        /// 是否可以自行輸入
        let allowsCustomModel: Bool

        /// 是否可以進入選擇模型的畫面
        let expectedResult: Bool
    }
}

private extension SettingsViewStateTests.BiometryScenario {

    /// 共用模組的辨識類型
    var sharedKind: SharedCapabilities.BiometryKind {
        switch self {
        case .faceID:
            .FACE

        case .touchID:
            .FINGERPRINT

        case .unavailable:
            .UNAVAILABLE
        }
    }

    /// 預期的 App 辨識類型
    var expectedKind: BiometricAuthService.BiometryKind {
        switch self {
        case .faceID:
            .faceID

        case .touchID:
            .touchID

        case .unavailable:
            .unavailable
        }
    }

    /// 預期的說明本地化鍵
    var expectedDescriptionKey: String {
        switch self {
        case .faceID:
            "settings.preference.message.whenEnabled"

        case .touchID:
            "settings.preference.message.whenEnabledLeaving"

        case .unavailable:
            "settings.preference.message.whenEnabledLeavingThe"
        }
    }
}

extension SettingsViewStateTests {

    /// 自填金鑰沒有完成的動作、原因與預期的說明
    enum KeyProblemScenario: CaseIterable {

        /// 沒有存成功
        case saveFailed

        /// 不能使用鑰匙圈，沒有存成功
        case saveUnavailable

        /// 沒有清除
        case clearFailed

        /// 不能使用鑰匙圈，沒有清除
        case clearUnavailable

        /// 沒有完成的動作
        var operation: SharedPresentation.settings.AiKeyOperation {
            switch self {
            case .saveFailed, .saveUnavailable:
                .SAVE

            case .clearFailed, .clearUnavailable:
                .CLEAR
            }
        }

        /// 失敗的原因
        var reason: SharedCapabilities.CredentialStorageFailure {
            switch self {
            case .saveFailed, .clearFailed:
                .FAILED

            case .saveUnavailable, .clearUnavailable:
                .UNAVAILABLE
            }
        }

        /// 預期的說明
        var expectedProblem: SettingsViewState.AIKeyProblem {
            switch self {
            case .saveFailed:
                .saveFailed

            case .saveUnavailable:
                .saveUnavailable

            case .clearFailed:
                .clearFailed

            case .clearUnavailable:
                .clearUnavailable
            }
        }

        /// 預期說明的本地化鍵
        var expectedMessageKey: String {
            switch self {
            case .saveFailed:
                "settings.preference.message.aiKeySaveFailed"

            case .saveUnavailable:
                "settings.preference.message.aiKeySaveUnavailable"

            case .clearFailed:
                "settings.preference.message.aiKeyClearFailed"

            case .clearUnavailable:
                "settings.preference.message.aiKeyClearUnavailable"
            }
        }
    }
}

// MARK: - Private Method

private extension SettingsViewStateTests {

    /// 建立其餘欄位都是預設值的共用模組狀態
    ///
    /// - Parameters:
    ///   - monthlyProfitGoalTwd: 月度目標的字串
    ///   - biometryKind: 裝置支援的辨識類型
    ///   - alert: 無法啟用 App 鎖定的說明
    ///   - isAiModelMenuLoading: 是否正在取得 AI 模型選單
    ///   - aiKeySource: 使用誰的金鑰
    ///   - aiKeyEditor: 自填金鑰的輸入畫面
    ///   - telemetryConsent: 是否同意收集紀錄
    /// - Returns: 還沒有收到選單的設定頁狀態
    func makeState(
        monthlyProfitGoalTwd: String = "80000",
        biometryKind: SharedCapabilities.BiometryKind = .UNAVAILABLE,
        alert: SharedPresentation.settings.SettingsAlert? = nil,
        isAiModelMenuLoading: Bool = false,
        aiKeySource: SharedPresentation.settings.AiKeySource? = nil,
        aiKeyEditor: SharedPresentation.settings.AiKeyEditor? = nil,
        telemetryConsent: SharedCapabilities.TelemetryConsent = .UNDECIDED
    ) -> SharedPresentation.settings.SettingsState {
        SharedPresentation.settings.SettingsState(
            preferences: SharedCapabilities.Preferences(
                language: .TRADITIONAL_CHINESE,
                defaultCurrencyCode: "TWD",
                monthlyProfitGoalTwd: monthlyProfitGoalTwd,
                isAiSummaryEnabled: false,
                aiSummaryProviderId: "anthropic",
                aiSummaryModel: nil,
                isBiometricUnlockEnabled: false,
                telemetryConsent: telemetryConsent
            ),
            availableCurrencyCodes: ["TWD"],
            biometryKind: biometryKind,
            alert: alert,
            appVersion: "1.0",
            showsMigrationStatusEntry: true,
            aiModelMenu: nil,
            isAiModelMenuLoading: isAiModelMenuLoading,
            allowsCustomAiModel: false,
            aiKeySource: aiKeySource,
            aiKeyEditor: aiKeyEditor
        )
    }
}
