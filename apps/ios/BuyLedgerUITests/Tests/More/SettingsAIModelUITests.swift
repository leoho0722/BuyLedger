//
//  SettingsAIModelUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/27.
//

import XCTest

/// 在設定頁選擇 AI 摘要模型的 UI 測試
@MainActor
final class SettingsAIModelUITests: BLUITestCase {

    // MARK: - Properties

    /// UI 測試模式的 AI 模型選單
    private let seededModels = AIModelSeedFixture()

    // spectra-scenario: ai-order-summary / Choosing a model from the backend menu
    /// 驗證選擇模型的畫面以選單的名稱列出後端提供的三個模型
    ///
    /// - Throws: 設定頁或選擇畫面未就緒、選項沒有出現時丟出測試錯誤
    func testOpenAIModelPicker_有選單_列出三個模型的名稱() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .empty))
        let settings = try SettingsScreen(app: app).open()
        try requireCondition(
            settings.hasAIModel(named: seededModels.sonnetName),
            in: app,
            "模型列沒有顯示選單的預設模型"
        )

        // When
        let picker = try settings.openAIModelPicker()
        let names = [
            try picker.optionLabel(for: seededModels.haikuID),
            try picker.optionLabel(for: seededModels.sonnetID),
            try picker.optionLabel(for: seededModels.opusID),
        ]

        // Then
        XCTAssertEqual(
            names,
            [
                seededModels.haikuName,
                seededModels.sonnetName,
                seededModels.opusName,
            ]
        )
    }

    // spectra-scenario: ai-order-summary / Choosing a model from the backend menu
    /// 驗證選擇 Haiku 之後離開設定頁再回來仍是 Haiku，開啟 AI 摘要時也用它產生
    ///
    /// - Throws: 必要的 UI 操作失敗或畫面未就緒時丟出測試錯誤
    func testAISummaryModelSelected_選擇Haiku_重新進入仍保留且摘要使用它() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .fullOrders, shouldUseAISummary: true))
        let settings = try SettingsScreen(app: app).open()

        // When
        try settings.openAIModelPicker().selectOption(seededModels.haikuID)
        try requireCondition(settings.waitUntilReady(), in: app, "選擇模型後沒有回到設定頁")
        try settings.leave(from: moreLayout(in: app))
        try settings.open()

        // Then
        XCTAssertTrue(
            settings.hasAIModel(named: seededModels.haikuName),
            "重新進入設定頁後應保留選擇的模型"
        )

        // When
        let summary = try OrdersScreen(app: app).open().openAISummary()
        let modelText = summary.summaryText("使用的模型：\(seededModels.haikuID)")

        // Then
        XCTAssertTrue(modelText.waitForExistence(timeout: 10), "AI 摘要沒有使用選擇的模型")
    }

    // spectra-scenario: ai-order-summary / The menu has never been received
    // spectra-scenario: ui-test-launch-harness / The menu is unavailable
    /// 驗證從未取得選單時，設定頁顯示目前的模型與說明，選擇畫面不列出任何模型
    ///
    /// - Throws: 設定頁或選擇畫面未就緒、說明沒有出現時丟出測試錯誤
    func testOpenAIModelPicker_從未取得選單_顯示目前的模型且不列出選項() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .empty, loadFailure: .aiModels))
        let settings = try SettingsScreen(app: app).open()
        try requireCondition(
            settings.modelsUnavailableMessage.waitForExistence(timeout: 10),
            in: app,
            "無法取得選單時沒有顯示說明"
        )
        try requireCondition(
            settings.hasAIModel(named: seededModels.sonnetID),
            in: app,
            "無法取得選單時沒有顯示目前的模型"
        )

        // When
        let picker = try settings.openAIModelPicker()

        // Then
        XCTAssertFalse(picker.hasOption(seededModels.haikuID, timeout: 0))
        XCTAssertFalse(picker.hasOption(seededModels.sonnetID, timeout: 0))
    }

    // spectra-scenario: ai-order-summary / The menu has never been received
    /// 驗證第一次無法取得選單時點重試，取得後說明消失，模型列改以選單的名稱顯示
    ///
    /// - Throws: 設定頁未就緒、說明沒有出現或重試無法點擊時丟出測試錯誤
    func testAIModelMenuRetryTapped_第二次取得選單_改以選單的名稱顯示() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .empty, loadFailure: .aiModelsFirstReadOnly))
        let settings = try SettingsScreen(app: app).open()
        try requireCondition(
            settings.modelsUnavailableMessage.waitForExistence(timeout: 10),
            in: app,
            "第一次無法取得選單時沒有顯示說明"
        )

        // When
        try settings.tapModelsRetry()

        // Then
        XCTAssertTrue(
            settings.hasAIModel(named: seededModels.sonnetName),
            "重試後沒有顯示選單的名稱"
        )
        XCTAssertFalse(settings.modelsUnavailableMessage.exists, "取得選單後仍顯示說明")
    }
}
