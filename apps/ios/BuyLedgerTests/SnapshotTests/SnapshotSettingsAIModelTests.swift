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

    /// 後端提供的三個模型，不在主執行緒的情境也要讀得到，所以標 `nonisolated`
    private nonisolated static let models = [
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
    @Test("模型列的三種選單狀態", arguments: MenuExample.all, [SnapshotAppearance.light, .dark, .largestText])
    func settingsView_各種選單狀態_顯示目前的模型(
        example: MenuExample,
        appearance: SnapshotAppearance
    ) {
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
            .frame(width: 393, height: appearance.height(regular: 620, largest: 1_500))

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: appearance.interfaceStyle)),
            named: "\(example.name)-\(appearance.name)"
        )
    }

    // spectra-scenario: ai-order-summary / A custom model is available only in Debug
    /// 驗證選擇畫面以選單的名稱列出模型並勾選目前的模型，只有可以自行輸入時才有輸入的入口與說明，畫面符合基準圖
    ///
    /// - Parameters:
    ///   - example: 可以選擇的模型與是否可以自行輸入
    ///   - appearance: 外觀與字級
    @Test("選擇模型的畫面", arguments: PickerExample.all, [SnapshotAppearance.light, .dark, .largestText])
    func settingsAIModelPicker_各種選項_以名稱列出模型(
        example: PickerExample,
        appearance: SnapshotAppearance
    ) {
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
            .frame(width: 393, height: appearance.height(regular: 480, largest: 900))

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: appearance.interfaceStyle)),
            named: "\(example.name)-\(appearance.name)"
        )
    }
}

// MARK: - Nested Types

extension SnapshotSettingsAIModelTests {

    /// 選單的狀態
    struct MenuExample: CustomTestStringConvertible, Sendable {

        /// 所有要驗證的狀態
        static let all: [MenuExample] = [
            // 收到選單
            Self(
                name: "available",
                aiModel: SnapshotSettingsAIModelTests.models[1],
                aiModelOptions: .available(SnapshotSettingsAIModelTests.models)
            ),
            // 從未收到選單，正在取得
            Self(name: "loading", aiModel: codeNamedModel, aiModelOptions: .loading),
            // 沒有選單可以使用
            Self(name: "unavailable", aiModel: codeNamedModel, aiModelOptions: .unavailable),
        ]

        /// 沒有選單時的目前模型，名稱等於代碼
        private static let codeNamedModel = SettingsViewState.AIModel(
            id: "claude-sonnet-5-6",
            name: "claude-sonnet-5-6"
        )

        /// 基準圖檔名使用的名稱
        let name: String

        /// 目前的模型
        let aiModel: SettingsViewState.AIModel

        /// 可以選擇的模型
        let aiModelOptions: SettingsViewState.AIModelOptions

        /// 顯示在測試結果裡的狀態名稱
        var testDescription: String {
            name
        }
    }

    /// 選擇畫面的內容
    struct PickerExample: CustomTestStringConvertible, Sendable {

        /// 所有要驗證的內容
        static let all: [PickerExample] = [
            // 正式版，只能從選單選擇
            Self(
                name: "menuOnly",
                aiModelOptions: .available(SnapshotSettingsAIModelTests.models),
                allowsCustomAIModel: false
            ),
            // Debug 版，可以自行輸入
            Self(
                name: "menuAndCustom",
                aiModelOptions: .available(SnapshotSettingsAIModelTests.models),
                allowsCustomAIModel: true
            ),
            // Debug 版，還沒有收到選單
            Self(name: "customOnly", aiModelOptions: .unavailable, allowsCustomAIModel: true),
            // 正式版，畫面開啟之後選單不能再使用
            Self(name: "noModels", aiModelOptions: .unavailable, allowsCustomAIModel: false),
        ]

        /// 基準圖檔名使用的名稱
        let name: String

        /// 可以選擇的模型
        let aiModelOptions: SettingsViewState.AIModelOptions

        /// 是否可以自行輸入
        let allowsCustomAIModel: Bool

        /// 顯示在測試結果裡的內容名稱
        var testDescription: String {
            name
        }
    }
}
