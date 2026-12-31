//
//  SettingsViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import BuyLedgerSharedPresentation
import Foundation

/// 設定頁顯示的值，由共用模組的設定頁狀態對映
struct SettingsViewState: SharedViewState, Sendable {

    // MARK: - Properties

    /// App 介面語言偏好
    var language: AppLanguage

    /// 是否啟用 AI 商品明細總結
    var isAISummaryEnabled: Bool

    /// AI 總結的供應商名稱，商品明細會傳給它
    var aiSummaryProviderName: String

    /// AI 總結目前使用的模型
    var aiModel: AIModel

    /// 可以選擇的 AI 摘要模型
    var aiModelOptions: AIModelOptions

    /// 是否可以自行輸入選單以外的模型
    var allowsCustomAIModel: Bool

    /// AI 總結目前使用誰的金鑰；還沒讀完時為 `nil`
    var aiKeySource: AIKeySource?

    /// 自填金鑰的輸入 sheet，沒有開啟時為 `nil`
    var aiKeyEditor: AIKeyEditor?

    /// 預設訂單幣別
    var defaultCurrency: CurrencyCode

    /// 可供選擇的幣別，依選單顯示的順序
    var availableCurrencies: [CurrencyCode]

    /// 每月淨獲利目標 (TWD)，0 代表未設定；共用模組交出的字串讀不懂時為 `nil`
    var monthlyProfitGoalTWD: Decimal?

    /// 是否已通過驗證並啟用 App 鎖定
    var isAppLockEnabled: Bool

    /// 是否同意收集使用情形、當機與執行速度的紀錄
    var isTelemetryAllowed: Bool

    /// 開啟設定頁當時裝置支援的辨識類型
    var biometryKind: BiometricAuthService.BiometryKind

    /// 無法啟用 App 鎖定的說明，沒有時為 `nil`
    var alert: Alert?

    /// App 版本與建置號顯示文字
    var appVersion: String

    /// 是否顯示資料遷移狀態頁的入口
    var showsMigrationStatusEntry: Bool
}

// MARK: - Init

extension SettingsViewState {

    /// 由共用模組的設定頁狀態建立
    ///
    /// - Parameters:
    ///   - state: 共用模組的設定頁狀態
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ state: SharedPresentation.settings.SettingsState, reader: SharedFieldReader) {
        let preferences = state.preferences
        let provider = AISummaryProvider(rawValue: preferences.aiSummaryProviderId)
            ?? SettingsSnapshot().aiSummaryProvider
        let biometryKind: BiometricAuthService.BiometryKind
        switch state.biometryKind {
        case .FACE:
            biometryKind = .faceID

        case .FINGERPRINT:
            biometryKind = .touchID

        case .UNAVAILABLE:
            biometryKind = .unavailable
        }
        self.init(
            language: AppLanguage(preferences.language),
            isAISummaryEnabled: preferences.isAiSummaryEnabled,
            aiSummaryProviderName: provider.displayName,
            aiModel: AIModel(state.aiModel),
            aiModelOptions: AIModelOptions(state.aiModelOptions),
            allowsCustomAIModel: state.allowsCustomAiModel,
            aiKeySource: state.aiKeySource.map { AIKeySource($0) },
            aiKeyEditor: state.aiKeyEditor.map {
                AIKeyEditor(
                    $0,
                    hasOwnKey: state.canClearAiKey,
                    providerName: provider.displayName
                )
            },
            defaultCurrency: CurrencyCode(rawValue: preferences.defaultCurrencyCode),
            availableCurrencies: state.availableCurrencyCodes.map { CurrencyCode(rawValue: $0) },
            monthlyProfitGoalTWD: reader.decimal(
                preferences.monthlyProfitGoalTwd,
                field: "monthlyProfitGoalTwd"
            ),
            isAppLockEnabled: preferences.isAppLockEnabled,
            isTelemetryAllowed: TelemetryConsent(preferences.telemetryConsent).isAllowed,
            biometryKind: biometryKind,
            alert: state.alert.map { Alert($0) },
            appVersion: state.appVersion,
            showsMigrationStatusEntry: state.showsMigrationStatusEntry
        )
    }
}

// MARK: - Nested Types

extension SettingsViewState {

    /// 可以取得鍵盤焦點的輸入欄
    enum FocusedField: Hashable {

        /// 每月目標金額欄
        case monthlyGoal
    }

    /// 後端提供的一個 AI 總結模型
    struct AIModel: Identifiable, Equatable, Sendable {

        /// 模型代碼
        let id: String

        /// 顯示名稱；選單沒有這個模型時等於代碼
        let name: String
    }

    /// 可以選擇的 AI 總結模型
    enum AIModelOptions: Equatable, Sendable {

        /// 沒有選單可以使用，正在取得
        case loading

        /// 沒有選單可以使用，要提供重試
        case unavailable

        /// 後端提供的模型，依顯示的順序
        case available([AIModel])

        /// 由共用模組的可選擇模型建立
        ///
        /// - Parameter options: 共用模組的可選擇模型
        init(_ options: any SharedPresentation.settings.AiModelOptions) {
            switch options.sealedType() {
            case .loading:
                self = .loading

            case .unavailable:
                self = .unavailable

            case .available(let available):
                self = .available(available.value.models.map { AIModel($0) })
            }
        }

        /// 目前可以選擇的模型，沒有選單時是空的
        var models: [AIModel] {
            switch self {
            case .loading, .unavailable:
                []

            case .available(let models):
                models
            }
        }
    }

    /// AI 總結使用的金鑰來源
    enum AIKeySource: Equatable, Sendable {

        /// 使用者自己存的金鑰
        case own

        /// 由 BuyLedger 提供
        case provided
    }

    /// 自填金鑰的輸入 sheet；輸入中的金鑰只留在 sheet，不放在這裡
    struct AIKeyEditor: Equatable, Identifiable, Sendable {

        /// 同一時間只有一張，內容改變時沿用同一張 sheet
        var id: String {
            "aiKeyEditor"
        }

        /// 金鑰的供應商名稱
        var providerName: String

        /// 是否已經存過自己的金鑰，存過才能清除
        var hasOwnKey: Bool

        /// 是否正在確認要不要清除
        var isConfirmingClear: Bool

        /// 儲存或清除是否正在進行，這段期間不能關閉
        var isWriting: Bool

        /// 沒有完成的動作與原因，沒有時為 `nil`
        var problem: AIKeyProblem?
    }

    /// 自填金鑰沒有存成功或沒有清除的原因
    struct AIKeyProblem: Equatable, Sendable {

        /// 沒有完成的動作
        let operation: Operation

        /// 沒有完成的原因
        let reason: Reason
    }

    /// 無法啟用 App 鎖定的說明
    enum Alert: Equatable, Sendable {

        /// 驗證失敗或取消
        case authenticationFailed

        /// 裝置沒有設定密碼，不能驗證
        case screenLockMissing

        /// 由共用模組的說明建立
        ///
        /// - Parameter alert: 共用模組的說明
        init(_ alert: SharedPresentation.settings.SettingsAlert) {
            switch alert {
            case .AUTHENTICATION_FAILED:
                self = .authenticationFailed

            case .SCREEN_LOCK_MISSING:
                self = .screenLockMissing
            }
        }

        /// 說明的內文
        var message: LocalizedStringResource {
            switch self {
            case .authenticationFailed:
                "settings.preference.message.authenticationFailedCancelled"

            case .screenLockMissing:
                "settings.preference.message.deviceCannotCurrently"
            }
        }
    }
}

extension SettingsViewState.AIKeySource {

    /// 由共用模組的來源建立
    ///
    /// - Parameter source: 共用模組的來源
    init(_ source: SharedPresentation.settings.AiKeySource) {
        switch source {
        case .OWN:
            self = .own

        case .PROVIDED:
            self = .provided
        }
    }

    /// 設定頁顯示的來源
    var title: LocalizedStringResource {
        switch self {
        case .own:
            "settings.preference.label.ownAiKey"

        case .provided:
            "settings.preference.label.providedAiKey"
        }
    }
}

extension SettingsViewState.AIKeyEditor {

    /// 由共用模組的輸入畫面建立
    ///
    /// - Parameters:
    ///   - editor: 共用模組的輸入畫面
    ///   - hasOwnKey: 是否已經存過自己的金鑰
    ///   - providerName: 供應商的顯示名稱
    init(
        _ editor: SharedPresentation.settings.AiKeyEditor,
        hasOwnKey: Bool,
        providerName: String
    ) {
        self.init(
            providerName: providerName,
            hasOwnKey: hasOwnKey,
            isConfirmingClear: editor.isConfirmingClear,
            isWriting: editor.isWriting,
            problem: editor.failure.map { SettingsViewState.AIKeyProblem($0) }
        )
    }
}

extension SettingsViewState.AIKeyProblem {

    /// 由共用模組的失敗建立
    ///
    /// - Parameter failure: 共用模組的失敗
    init(_ failure: SharedPresentation.settings.AiKeyFailure) {
        switch failure.operation {
        case .SAVE:
            operation = .save

        case .CLEAR:
            operation = .clear
        }

        switch failure.reason {
        case .FAILED:
            reason = .failed

        case .UNAVAILABLE:
            reason = .unavailable
        }
    }

    /// 沒有完成的動作
    enum Operation: Equatable, Sendable {

        /// 儲存金鑰
        case save

        /// 清除金鑰
        case clear
    }

    /// 沒有完成的原因
    enum Reason: Equatable, Sendable {

        /// 可以再試
        case failed

        /// 裝置不能使用鑰匙圈
        case unavailable
    }

    /// sheet 裡顯示的說明
    var message: LocalizedStringResource {
        switch (operation, reason) {
        case (.save, .failed):
            "settings.preference.message.aiKeySaveFailed"

        case (.save, .unavailable):
            "settings.preference.message.aiKeySaveUnavailable"

        case (.clear, .failed):
            "settings.preference.message.aiKeyClearFailed"

        case (.clear, .unavailable):
            "settings.preference.message.aiKeyClearUnavailable"
        }
    }
}

extension SettingsViewState.AIModel {

    /// 由共用模組的模型建立
    ///
    /// - Parameter model: 共用模組的模型
    init(_ model: SharedCapabilities.AiMenuModel) {
        self.init(id: model.id, name: model.name)
    }
}

// MARK: - Computed Properties

extension SettingsViewState {

    /// 是否可以進入選擇模型的畫面：選單有模型，或可以自行輸入
    var canChooseAIModel: Bool {
        allowsCustomAIModel || !aiModelOptions.models.isEmpty
    }

    /// 正在取得選單時「模型」列朗讀的值，包含轉圈代表的載入中；其他時候為 `nil`
    var aiModelLoadingDescription: LocalizedStringResource? {
        guard aiModelOptions == .loading else {
            return nil
        }
        return LocalizedStringResource(
            "settings.preference.accessibility.modelLoading",
            defaultValue: "\(aiModel.name)"
        )
    }

    /// 依裝置辨識類型顯示的 App 鎖定說明
    var protectionDescription: LocalizedStringResource {
        switch biometryKind {
        case .faceID:
            "settings.preference.message.whenEnabled"

        case .touchID:
            "settings.preference.message.whenEnabledLeaving"

        case .unavailable:
            "settings.preference.message.whenEnabledLeavingThe"
        }
    }

    /// AI 總結開關下方的說明：開啟後會把哪些欄位傳給哪個供應商，以及不含什麼
    var aiSummaryDisclosure: LocalizedStringResource {
        LocalizedStringResource(
            "settings.preference.message.tapAiSummary",
            defaultValue: "\(aiSummaryProviderName)"
        )
    }

    /// 無法啟用 App 鎖定的說明或自填金鑰的 sheet 正在呈現；語言、幣別與模型的選項是推入的頁面，不算在內
    var isPresentingModal: Bool {
        alert != nil || aiKeyEditor != nil
    }

    #if DEBUG

    /// Preview 與畫面快照使用的固定內容，偏好是還沒改過任何設定時的值，並已收到模型選單
    static var sample: SettingsViewState {
        let snapshot = SettingsSnapshot()
        let defaultModel = AIModel(id: snapshot.aiSummaryModel, name: "Claude Sonnet 5.6")
        return SettingsViewState(
            language: snapshot.language,
            isAISummaryEnabled: snapshot.isAISummaryEnabled,
            aiSummaryProviderName: snapshot.aiSummaryProvider.displayName,
            aiModel: defaultModel,
            aiModelOptions: .available([
                AIModel(id: "claude-haiku-5-5", name: "Claude Haiku 5.5"),
                defaultModel,
                AIModel(id: "claude-opus-5-6", name: "Claude Opus 5.6"),
            ]),
            allowsCustomAIModel: false,
            aiKeySource: .provided,
            aiKeyEditor: nil,
            defaultCurrency: snapshot.defaultCurrency,
            availableCurrencies: SampleLedger().currencyCodes,
            monthlyProfitGoalTWD: snapshot.monthlyProfitGoalTWD,
            isAppLockEnabled: snapshot.isAppLockEnabled,
            isTelemetryAllowed: snapshot.telemetryConsent.isAllowed,
            biometryKind: .unavailable,
            alert: nil,
            appVersion: "1.0",
            showsMigrationStatusEntry: true
        )
    }

    #endif
}

// MARK: - Internal Method

extension SettingsViewState {

    /// 狀態改變之後應該聚焦的輸入欄；月度目標讀不懂時欄位消失，開啟自填金鑰的 sheet 時蓋住欄位，都收起鍵盤
    ///
    /// - Parameters:
    ///   - previous: 改變之前的畫面值
    ///   - current: 目前聚焦的輸入欄
    /// - Returns: 應該聚焦的輸入欄，`nil` 時收起鍵盤
    func resolvedFocus(from previous: Self, current: FocusedField?) -> FocusedField? {
        monthlyProfitGoalTWD == nil || aiKeyEditor != nil ? nil : current
    }
}
