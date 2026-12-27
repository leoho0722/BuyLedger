//
//  PreferencesCasesParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

@testable import BuyLedger

/// 偏好設定的案例表：各個鍵的原始值讀成設定快照，以及設定快照寫回原始值
///
/// - Note: 浮點數寫成字串；寫成 JSON 數字時，比對會放過最後幾位的差異，也寫不出非數字
struct PreferencesCasesParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "preferences-cases"

    /// 輸入含超過公式位數上限的原始值，所以不檢查公式的輸入規則
    let appliesInputRules = false
}

// MARK: - Nested Types

extension PreferencesCasesParity {

    /// 案例做的事
    enum Operation: String, Codable {

        /// 讀出設定
        case read

        /// 寫入設定後再讀回
        case write
    }

    /// 偏好儲存的原始內容，依值的型別分開
    struct StoredValues: Codable {

        /// 各鍵保存的字串
        var strings: [String: String]

        /// 各鍵保存的布林值
        var booleans: [String: Bool]

        /// 各鍵保存的浮點數，寫成能讀回同一個值的最短十進位字串，非數字是 `NaN`
        var doubles: [String: String]
    }

    /// 設定快照的各欄位
    struct Snapshot: Codable {

        /// 介面語言保存的字串
        var language: String

        /// 預設幣別代碼
        var defaultCurrencyCode: String

        /// 每月淨獲利目標的十進位字串
        var monthlyProfitGoalTwd: String

        /// 是否啟用 AI 摘要
        var isAiSummaryEnabled: Bool

        /// AI 摘要供應商代碼
        var aiSummaryProviderId: String

        /// AI 摘要模型名稱
        var aiSummaryModel: String

        /// 是否啟用 App 鎖定
        var isBiometricUnlockEnabled: Bool

        /// 收集紀錄的選擇保存的字串
        var telemetryConsent: String
    }

    /// 案例輸入
    struct Input: Codable {

        /// 案例做的事
        var operation: Operation

        /// 動作之前偏好儲存已有的內容
        var stored: StoredValues

        /// 要寫入的設定；讀取案例為缺值
        @ExplicitNull var preferences: Snapshot?
    }

    /// 案例結果
    struct Expected: Codable {

        /// 讀到的設定；寫入案例是寫入後讀回的內容
        var preferences: Snapshot

        /// 寫入後偏好儲存的內容；讀取案例為缺值
        @ExplicitNull var stored: StoredValues?
    }
}

// MARK: - ParitySubjectProtocol

extension PreferencesCasesParity: ParitySubjectProtocol {

    /// 先讀取案例，再寫入案例
    var cases: [ParityCase<Input>] {
        readCases + writeCases
    }

    /// 以現行 `SettingsService` 讀寫記憶體內的偏好儲存
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 讀到的設定與寫入後的偏好儲存內容
    /// - Throws: 寫入案例缺少設定，或字串無法轉成需要的值時拋出 `ParityFixtureError.invalidInput`
    func evaluate(_ input: Input) throws(ParityFixtureError) -> Expected {
        let store = MockUserDefaultsStore()
        for (key, value) in input.stored.strings {
            store.set(value, forKey: key)
        }
        for (key, value) in input.stored.booleans {
            store.set(value, forKey: key)
        }
        for (key, text) in input.stored.doubles {
            guard let value = Double(text) else {
                throw .invalidInput(reason: "\(key) 不是浮點數：\(text)")
            }
            store.set(value, forKey: key)
        }
        let service = SettingsService(userDefaultsStore: store)

        switch input.operation {
        case .read:
            return Expected(preferences: snapshot(of: service.load()), stored: nil)

        case .write:
            guard let preferences = input.preferences else {
                throw .invalidInput(reason: "write 需要 preferences")
            }
            service.save(try settings(from: preferences))
            let stored = try storedValues(of: store)
            return Expected(preferences: snapshot(of: service.load()), stored: stored)
        }
    }
}

// MARK: - Private Method

private extension PreferencesCasesParity {

    /// 由偏好儲存讀出設定的案例
    var readCases: [ParityCase<Input>] {
        [
            read("no stored values"),
            read(
                "every key",
                strings: [
                    "settings.language": "english",
                    "settings.defaultCurrency": "JPY",
                    "settings.aiSummaryProvider": "anthropic",
                    "settings.aiSummaryModel": "claude-opus-5-5",
                    "settings.telemetryConsent": "granted",
                ],
                booleans: [
                    "settings.useAiSummary": true,
                    "settings.isBiometricUnlockEnabled": true,
                ],
                doubles: ["settings.monthlyProfitGoalTwd": "12345.67"]
            ),
            read("unknown language", strings: ["settings.language": "french"]),
            read(
                "unknown language with other settings stored",
                strings: [
                    "settings.language": "french",
                    "settings.defaultCurrency": "JPY",
                    "settings.aiSummaryProvider": "anthropic",
                    "settings.aiSummaryModel": "claude-opus-5-5",
                ],
                booleans: [
                    "settings.useAiSummary": true,
                    "settings.isBiometricUnlockEnabled": true,
                ],
                doubles: ["settings.monthlyProfitGoalTwd": "12345.67"]
            ),
            read("empty language", strings: ["settings.language": ""]),
            read("empty default currency", strings: ["settings.defaultCurrency": ""]),
            read("unlisted default currency", strings: ["settings.defaultCurrency": "XYZ"]),
            read(
                "unsupported provider with a model",
                strings: [
                    "settings.aiSummaryProvider": "retired-provider",
                    "settings.aiSummaryModel": "some-model",
                ]
            ),
            read(
                "provider code with different case",
                strings: [
                    "settings.aiSummaryProvider": "Anthropic",
                    "settings.aiSummaryModel": "claude-opus-5-5",
                ]
            ),
            read(
                "empty provider with a model",
                strings: [
                    "settings.aiSummaryProvider": "",
                    "settings.aiSummaryModel": "claude-opus-5-5",
                ]
            ),
            read(
                "model without a provider",
                strings: ["settings.aiSummaryModel": "claude-opus-5-5"]
            ),
            read("provider without a model", strings: ["settings.aiSummaryProvider": "anthropic"]),
            read(
                "provider with an empty model",
                strings: [
                    "settings.aiSummaryProvider": "anthropic",
                    "settings.aiSummaryModel": "",
                ]
            ),
            read(
                "provider with a custom model",
                strings: [
                    "settings.aiSummaryProvider": "anthropic",
                    "settings.aiSummaryModel": "custom-model",
                ]
            ),
            read("declined telemetry", strings: ["settings.telemetryConsent": "denied"]),
            read("undecided telemetry", strings: ["settings.telemetryConsent": "undecided"]),
            read("unknown telemetry choice", strings: ["settings.telemetryConsent": "maybe"]),
            readGoal("0"),
            readGoal("12345.67"),
            readGoal("120000"),
            readGoal("10000000"),
            readGoal("-500"),
            readGoal("12345.670000000002"),
            readGoal("1.005"),
            readGoal("33.33"),
            readGoal("1234567.89"),
            readGoal("9999999.99"),
            // 現行轉換不接受無限大，所以只錄非數字與超過十進位字串位數上限的值
            readGoal("NaN"),
            readGoal("1e40"),
        ]
    }

    /// 把設定寫回偏好儲存的案例
    var writeCases: [ParityCase<Input>] {
        [
            write("default settings"),
            write(
                "every setting changed",
                Snapshot(
                    language: "english",
                    defaultCurrencyCode: "JPY",
                    monthlyProfitGoalTwd: "12345.67",
                    isAiSummaryEnabled: true,
                    aiSummaryProviderId: "anthropic",
                    aiSummaryModel: "claude-opus-5-5",
                    isBiometricUnlockEnabled: true,
                    telemetryConsent: "granted"
                )
            ),
            write("model outside the candidates", defaultSnapshot(model: "custom-model")),
            writeGoal("0"),
            writeGoal("12345.67"),
            writeGoal("10000000"),
            writeGoal("-500"),
            writeGoal("0.07"),
            writeGoal("1.005"),
            writeGoal("1234567.89"),
            writeGoal("12345678901234567.89"),
            writeGoal("NaN"),
        ]
    }

    /// 建立讀取案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - strings: 已保存的字串
    ///   - booleans: 已保存的布林值
    ///   - doubles: 已保存的浮點數字串
    /// - Returns: 讀取案例
    func read(
        _ name: String,
        strings: [String: String] = [:],
        booleans: [String: Bool] = [:],
        doubles: [String: String] = [:]
    ) -> ParityCase<Input> {
        ParityCase(
            name: "read \(name)",
            input: Input(
                operation: .read,
                stored: StoredValues(strings: strings, booleans: booleans, doubles: doubles),
                preferences: nil
            )
        )
    }

    /// 建立只保存月目標的讀取案例
    ///
    /// - Parameter goal: 保存的浮點數字串
    /// - Returns: 讀取案例
    func readGoal(_ goal: String) -> ParityCase<Input> {
        read("goal \(goal)", doubles: ["settings.monthlyProfitGoalTwd": goal])
    }

    /// 建立寫入空白偏好儲存的案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - preferences: 要寫入的設定，預設為全部使用預設值
    /// - Returns: 寫入案例
    func write(_ name: String, _ preferences: Snapshot? = nil) -> ParityCase<Input> {
        ParityCase(
            name: "write \(name)",
            input: Input(
                operation: .write,
                stored: StoredValues(strings: [:], booleans: [:], doubles: [:]),
                preferences: preferences ?? defaultSnapshot()
            )
        )
    }

    /// 建立只改月目標的寫入案例
    ///
    /// - Parameter goal: 月目標的十進位字串
    /// - Returns: 寫入案例
    func writeGoal(_ goal: String) -> ParityCase<Input> {
        write("goal \(goal)", defaultSnapshot(goal: goal))
    }

    /// 建立只改指定欄位的預設設定
    ///
    /// - Parameters:
    ///   - goal: 月目標的十進位字串
    ///   - model: AI 摘要模型名稱
    /// - Returns: 其他欄位都是預設值的設定
    func defaultSnapshot(
        goal: String = "80000",
        model: String = "claude-sonnet-5-6"
    ) -> Snapshot {
        Snapshot(
            language: "traditionalChinese",
            defaultCurrencyCode: "TWD",
            monthlyProfitGoalTwd: goal,
            isAiSummaryEnabled: false,
            aiSummaryProviderId: "anthropic",
            aiSummaryModel: model,
            isBiometricUnlockEnabled: false,
            telemetryConsent: "undecided"
        )
    }

    /// 把設定快照寫成案例表的欄位
    ///
    /// - Parameter settings: 現行服務讀到的設定
    /// - Returns: 案例表的欄位
    func snapshot(of settings: SettingsSnapshot) -> Snapshot {
        Snapshot(
            language: settings.language.rawValue,
            defaultCurrencyCode: settings.defaultCurrency.rawValue,
            monthlyProfitGoalTwd: CanonicalDecimal(settings.monthlyProfitGoalTWD).text,
            isAiSummaryEnabled: settings.isAISummaryEnabled,
            aiSummaryProviderId: settings.aiSummaryProvider.rawValue,
            aiSummaryModel: settings.aiSummaryModel,
            isBiometricUnlockEnabled: settings.isBiometricUnlockEnabled,
            telemetryConsent: settings.telemetryConsent.rawValue
        )
    }

    /// 由案例表的欄位組出要寫入的設定快照
    ///
    /// - Parameter snapshot: 案例表的欄位
    /// - Returns: 設定快照
    /// - Throws: 供應商代碼或月目標無法辨識時拋出 `ParityFixtureError.invalidInput`
    func settings(
        from snapshot: Snapshot
    ) throws(ParityFixtureError) -> SettingsSnapshot {
        guard let provider = AISummaryProvider(rawValue: snapshot.aiSummaryProviderId) else {
            throw .invalidInput(reason: "認不得的供應商：\(snapshot.aiSummaryProviderId)")
        }
        return SettingsSnapshot(
            language: AppLanguage(storedValue: snapshot.language),
            defaultCurrency: CurrencyCode(rawValue: snapshot.defaultCurrencyCode),
            monthlyProfitGoalTWD: try decimal(from: snapshot.monthlyProfitGoalTwd),
            isAISummaryEnabled: snapshot.isAiSummaryEnabled,
            aiSummaryProvider: provider,
            aiSummaryModel: snapshot.aiSummaryModel,
            isBiometricUnlockEnabled: snapshot.isBiometricUnlockEnabled,
            telemetryConsent: TelemetryConsent(storedValue: snapshot.telemetryConsent)
        )
    }

    /// 整理偏好儲存依序收到的寫入，同一個鍵以最後一次為準
    ///
    /// - Parameter store: 記錄寫入的偏好儲存
    /// - Returns: 目前保存的內容
    /// - Throws: 浮點數無法寫成字串時拋出 `ParityFixtureError.invalidInput`
    func storedValues(
        of store: MockUserDefaultsStore
    ) throws(ParityFixtureError) -> StoredValues {
        var values = StoredValues(strings: [:], booleans: [:], doubles: [:])
        for argument in store.stringSetReceivedArguments {
            values.strings[argument.key] = argument.value
        }
        for argument in store.boolSetReceivedArguments {
            values.booleans[argument.key] = argument.value
        }
        for argument in store.doubleSetReceivedArguments {
            values.doubles[argument.key] = try text(of: argument.value)
        }
        return values
    }

    /// 把浮點數寫成能讀回同一個值的最短十進位字串
    ///
    /// - Parameter value: 浮點數
    /// - Returns: 正規化十進位字串，非數字是 `NaN`
    /// - Throws: 無法寫成十進位字串時拋出 `ParityFixtureError.invalidInput`
    func text(of value: Double) throws(ParityFixtureError) -> String {
        guard !value.isNaN else {
            return "NaN"
        }
        // `description` 是能讀回同一個浮點數的最短寫法
        return CanonicalDecimal(try decimal(from: value.description)).text
    }

    /// 讀取案例表的十進位字串
    ///
    /// - Parameter text: 十進位字串或 `NaN`
    /// - Returns: 十進位數值
    /// - Throws: 字串無法讀取時拋出 `ParityFixtureError.invalidInput`
    func decimal(from text: String) throws(ParityFixtureError) -> Decimal {
        guard text != "NaN" else {
            return .nan
        }
        guard let value = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) else {
            throw .invalidInput(reason: "不是十進位字串：\(text)")
        }
        return value
    }
}
