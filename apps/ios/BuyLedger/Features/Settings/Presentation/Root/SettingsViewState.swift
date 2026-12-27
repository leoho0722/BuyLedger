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

    /// AI 摘要目前使用的模型
    var aiModel: AIModel

    /// 可以選擇的 AI 摘要模型
    var aiModelOptions: AIModelOptions

    /// 是否可以自行輸入選單以外的模型
    var allowsCustomAIModel: Bool

    /// 預設訂單幣別
    var defaultCurrency: CurrencyCode

    /// 可供選擇的幣別，依選單顯示的順序
    var availableCurrencies: [CurrencyCode]

    /// 每月淨獲利目標 (TWD)，0 代表未設定；共用模組交出的字串讀不懂時為 `nil`
    var monthlyProfitGoalTWD: Decimal?

    /// 是否已通過驗證並啟用 App 鎖定
    var isBiometricUnlockEnabled: Bool

    /// 開啟設定頁當時裝置支援的辨識類型
    var biometryType: BiometricAuthService.BiometryKind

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
        let biometryType: BiometricAuthService.BiometryKind
        switch state.biometryKind {
        case .FACE:
            biometryType = .faceID

        case .FINGERPRINT:
            biometryType = .touchID

        case .UNAVAILABLE:
            biometryType = .unavailable
        }
        self.init(
            language: AppLanguage(preferences.language),
            isAISummaryEnabled: preferences.isAiSummaryEnabled,
            aiModel: AIModel(state.aiModel),
            aiModelOptions: AIModelOptions(state.aiModelOptions),
            allowsCustomAIModel: state.allowsCustomAiModel,
            defaultCurrency: CurrencyCode(rawValue: preferences.defaultCurrencyCode),
            availableCurrencies: state.availableCurrencyCodes.map { CurrencyCode(rawValue: $0) },
            monthlyProfitGoalTWD: reader.decimal(
                preferences.monthlyProfitGoalTwd,
                field: "monthlyProfitGoalTwd"
            ),
            isBiometricUnlockEnabled: preferences.isBiometricUnlockEnabled,
            biometryType: biometryType,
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

    /// 後端提供的一個 AI 摘要模型
    struct AIModel: Identifiable, Equatable, Sendable {

        /// 模型代碼
        let id: String

        /// 顯示名稱；選單沒有這個模型時等於代碼
        let name: String
    }

    /// 可以選擇的 AI 摘要模型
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

    /// 無法啟用 App 鎖定的說明
    enum Alert: Equatable, Sendable {

        /// 驗證失敗或取消
        case authenticationFailed

        /// 裝置目前不能進行本機驗證
        case deviceUnsupported

        /// 由共用模組的說明建立
        ///
        /// - Parameter alert: 共用模組的說明
        init(_ alert: SharedPresentation.settings.SettingsAlert) {
            switch alert {
            case .AUTHENTICATION_FAILED:
                self = .authenticationFailed

            case .DEVICE_UNSUPPORTED:
                self = .deviceUnsupported
            }
        }

        /// 說明的內文
        var message: LocalizedStringResource {
            switch self {
            case .authenticationFailed:
                "settings.preference.message.authenticationFailedCancelled"

            case .deviceUnsupported:
                "settings.preference.message.deviceCannotCurrently"
            }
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
        switch biometryType {
        case .faceID:
            "settings.preference.message.whenEnabled"

        case .touchID:
            "settings.preference.message.whenEnabledLeaving"

        case .unavailable:
            "settings.preference.message.whenEnabledLeavingThe"
        }
    }

    /// 無法啟用 App 鎖定的說明正在呈現；語言、幣別與模型的選項是推入的頁面，不算在內
    var isPresentingModal: Bool {
        alert != nil
    }

    #if DEBUG

    /// Preview 與畫面快照使用的固定內容，偏好是還沒改過任何設定時的值，並已收到模型選單
    static var sample: SettingsViewState {
        let snapshot = SettingsSnapshot.default
        let defaultModel = AIModel(id: snapshot.aiSummaryModel, name: "Claude Sonnet 5.6")
        return SettingsViewState(
            language: snapshot.language,
            isAISummaryEnabled: snapshot.isAISummaryEnabled,
            aiModel: defaultModel,
            aiModelOptions: .available([
                AIModel(id: "claude-haiku-5-5", name: "Claude Haiku 5.5"),
                defaultModel,
                AIModel(id: "claude-opus-5-6", name: "Claude Opus 5.6"),
            ]),
            allowsCustomAIModel: false,
            defaultCurrency: snapshot.defaultCurrency,
            availableCurrencies: CurrencyCode.defaults,
            monthlyProfitGoalTWD: snapshot.monthlyProfitGoalTWD,
            isBiometricUnlockEnabled: snapshot.isBiometricUnlockEnabled,
            biometryType: .unavailable,
            alert: nil,
            appVersion: "1.0",
            showsMigrationStatusEntry: true
        )
    }

    #endif
}

// MARK: - Internal Method

extension SettingsViewState {

    /// 狀態改變之後應該聚焦的輸入欄；月度目標讀不懂時欄位消失，收起鍵盤
    ///
    /// - Parameters:
    ///   - previous: 改變之前的畫面值
    ///   - current: 目前聚焦的輸入欄
    /// - Returns: 應該聚焦的輸入欄，`nil` 時收起鍵盤
    func resolvedFocus(from previous: Self, current: FocusedField?) -> FocusedField? {
        monthlyProfitGoalTWD == nil ? nil : current
    }
}
