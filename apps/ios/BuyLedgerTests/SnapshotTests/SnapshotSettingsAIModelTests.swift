//
//  SnapshotSettingsAIModelTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/27.
//

import SnapshotTesting
import SwiftUI
import Testing

@testable import BuyLedger

/// 設定頁「模型」列與選擇畫面的快照測試，涵蓋有選單、載入中與無法取得選單
@MainActor
struct SnapshotSettingsAIModelTests {

    // MARK: - Properties

    /// 後端提供的三個模型
    private static let models = [
        SettingsViewState.AIModel(id: "claude-haiku-5-5", name: "Claude Haiku 5.5"),
        SettingsViewState.AIModel(id: "claude-sonnet-5-6", name: "Claude Sonnet 5.6"),
        SettingsViewState.AIModel(id: "claude-opus-5-6", name: "Claude Opus 5.6"),
    ]

    // spectra-scenario: ai-order-summary / The menu has never been received
    /// 驗證設定頁的 AI 區段在每一種選單狀態與外觀下都顯示目前的模型，畫面符合基準圖
    ///
    /// - Parameters:
    ///   - example: 選單的狀態
    ///   - appearance: 外觀與字級
    /// - Note: 正式版的組態，不能自行輸入模型；沒有選單時「模型」列沒有箭頭
    @Test("模型列的三種選單狀態", arguments: MenuExample.allCases, Appearance.allCases)
    func settingsView_各種選單狀態_顯示目前的模型(example: MenuExample, appearance: Appearance) {
        // Given
        var viewState = SettingsViewState.sample
        viewState.isAISummaryEnabled = true
        viewState.aiModel = example.aiModel
        viewState.aiModelOptions = example.aiModelOptions

        // When
        let view = NavigationStack {
            SettingsView(host: SettingsStoreFactory.Handle(fixed: viewState).host) { _ in
            }
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.dynamicTypeSize, appearance.dynamicTypeSize)
            .frame(width: 393, height: appearance == .largestText ? 1_500 : 620)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: appearance.interfaceStyle)),
            named: "\(example.rawValue)-\(appearance.rawValue)"
        )
    }

    // spectra-scenario: ai-order-summary / A custom model is available only in Debug
    /// 驗證選擇畫面以選單的名稱列出模型並勾選目前的模型，只有可以自行輸入時才有輸入的入口與說明，畫面符合基準圖
    ///
    /// - Parameters:
    ///   - example: 可以選擇的模型與是否可以自行輸入
    ///   - appearance: 外觀與字級
    @Test("選擇模型的畫面", arguments: PickerExample.allCases, Appearance.allCases)
    func settingsAIModelPicker_各種選項_以名稱列出模型(example: PickerExample, appearance: Appearance) {
        // Given
        var viewState = SettingsViewState.sample
        viewState.aiModel = Self.models[1]
        viewState.aiModelOptions = example.aiModelOptions
        viewState.allowsCustomAIModel = example.allowsCustomAIModel

        // When
        let view = NavigationStack {
            SettingsAIModelPicker(viewState: viewState) { _ in
            }
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.dynamicTypeSize, appearance.dynamicTypeSize)
            .frame(width: 393, height: appearance == .largestText ? 900 : 480)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: appearance.interfaceStyle)),
            named: "\(example.rawValue)-\(appearance.rawValue)"
        )
    }
}

// MARK: - Nested Types

extension SnapshotSettingsAIModelTests {

    /// 要驗證的外觀與字級
    enum Appearance: String, CaseIterable, Sendable {

        /// 淺色外觀
        case light

        /// 深色外觀
        case dark

        /// 支援範圍內最大的字級 (AX3)，淺色外觀
        case largestText

        /// 解析動態色彩時使用的外觀
        var interfaceStyle: UIUserInterfaceStyle {
            self == .dark ? .dark : .light
        }

        /// 文字大小
        var dynamicTypeSize: DynamicTypeSize {
            self == .largestText ? .accessibility3 : .large
        }
    }

    /// 選單的狀態
    enum MenuExample: String, CaseIterable, Sendable {

        /// 收到選單
        case available

        /// 從未收到選單，正在取得
        case loading

        /// 沒有選單可以使用
        case unavailable

        /// 目前的模型；沒有選單時名稱等於代碼
        @MainActor
        var aiModel: SettingsViewState.AIModel {
            switch self {
            case .available:
                return SnapshotSettingsAIModelTests.models[1]

            case .loading, .unavailable:
                return SettingsViewState.AIModel(id: "claude-sonnet-5-6", name: "claude-sonnet-5-6")
            }
        }

        /// 可以選擇的模型
        @MainActor
        var aiModelOptions: SettingsViewState.AIModelOptions {
            switch self {
            case .available:
                return .available(SnapshotSettingsAIModelTests.models)

            case .loading:
                return .loading

            case .unavailable:
                return .unavailable
            }
        }
    }

    /// 選擇畫面的內容
    enum PickerExample: String, CaseIterable, Sendable {

        /// 正式版，只能從選單選擇
        case menuOnly

        /// Debug 版，可以自行輸入
        case menuAndCustom

        /// Debug 版，還沒有收到選單
        case customOnly

        /// 正式版，畫面開啟之後選單不能再使用
        case noModels

        /// 可以選擇的模型
        @MainActor
        var aiModelOptions: SettingsViewState.AIModelOptions {
            switch self {
            case .menuOnly, .menuAndCustom:
                return .available(SnapshotSettingsAIModelTests.models)

            case .customOnly, .noModels:
                return .unavailable
            }
        }

        /// 是否可以自行輸入
        var allowsCustomAIModel: Bool {
            self == .menuAndCustom || self == .customOnly
        }
    }
}
