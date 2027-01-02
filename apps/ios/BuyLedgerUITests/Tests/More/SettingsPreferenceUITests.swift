//
//  SettingsPreferenceUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/25.
//

import XCTest

/// 設定頁開關寫入偏好的 UI 測試
@MainActor
final class SettingsPreferenceUITests: BLUITestCase {

    /// 驗證切換 AI 摘要的開關後值改變，離開設定頁再回來仍是新值
    ///
    /// - Throws: 設定頁未就緒、開關沒有值或點擊後沒有改變時丟出測試錯誤
    func testAISummaryToggled_切換後離開再返回_保留新的值() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .empty))
        let settings = try SettingsScreen(app: app).open()
        let initialValue = try requireValue(settings.aiSummaryValue(), in: app, "AI 摘要的開關沒有值")

        // When
        let toggledValue = try settings.toggleAISummary()
        try settings.leave(from: moreLayout(in: app))
        try settings.open()

        // Then
        XCTAssertNotEqual(toggledValue, initialValue)
        XCTAssertEqual(settings.aiSummaryValue(), toggledValue, "重新進入設定頁後應保留切換後的值")
    }

    // spectra-scenario: telemetry-transparency / The policy opens in the language of the app
    /// 驗證設定頁的隱私權政策依 App 的語言開到中文或英文的段落
    ///
    /// - Throws: 設定頁未就緒或沒有開啟網址時丟出測試錯誤
    func testOpenPrivacyPolicy_正體中文與英文_開到對應的段落() throws {
        // Given
        let languages: [LaunchOptions.Language] = [.traditionalChinese, .english]

        // When
        let addresses = try languages.map { language in
            let app = try launch(LaunchOptions(language: language, showsOpenedAddress: true))
            return try SettingsScreen(app: app).open().openPrivacyPolicy()
        }

        // Then
        XCTAssertEqual(
            addresses,
            ["https://buyledger.leoho.app/privacy", "https://buyledger.leoho.app/privacy#en"]
        )
    }

    // spectra-scenario: api-key-handling / The saved value is never shown
    // spectra-scenario: api-key-handling / Blank input is not saved
    /// 驗證只有空白時不能儲存；儲存自己的金鑰後列上顯示使用自己的，再開啟時輸入欄是空的
    ///
    /// - Throws: 設定頁或 sheet 未就緒、無法輸入或點擊時丟出測試錯誤
    func testAIKeySaveTapped_輸入後儲存_顯示使用自己的而且不顯示內容() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .empty))
        let settings = try SettingsScreen(app: app).open()
        let initialSource = settings.aiKeySource(waitingFor: "BuyLedger 提供")
        let editor = try settings.openAIKeyEditor()
        let emptyValue = editor.fieldValue()

        // When
        try editor.appendText("   ")
        let blankValue = editor.fieldValue()
        let isSaveEnabledForBlank = editor.isSaveEnabled
        try editor.appendText("ui-test-typed-key")
        try editor.save()
        let savedSource = settings.aiKeySource(waitingFor: "自己的金鑰")
        let reopenedEditor = try settings.openAIKeyEditor()

        // Then
        XCTAssertEqual(initialSource, "BuyLedger 提供", "沒有自己的金鑰時應由 BuyLedger 提供")
        XCTAssertNotEqual(blankValue, emptyValue, "空白應已輸入到欄位")
        XCTAssertFalse(isSaveEnabledForBlank, "只有空白時不應能儲存")
        XCTAssertEqual(savedSource, "自己的金鑰", "儲存後金鑰列應改為使用自己的")
        XCTAssertEqual(reopenedEditor.fieldValue(), emptyValue, "再開啟時輸入欄應是空的")
        XCTAssertTrue(reopenedEditor.canClear, "存過金鑰後應能清除")
    }

    // spectra-scenario: ui-test-launch-harness / Starting with a saved key
    // spectra-scenario: api-key-handling / Clearing on iOS removes the synced key
    /// 驗證清除前先說明會從哪些裝置移除，取消時仍使用自己的金鑰，確認後改回由 BuyLedger 提供
    ///
    /// - Throws: 設定頁或 sheet 未就緒、確認對話框沒有出現時丟出測試錯誤
    func testAIKeyClearConfirmed_取消後再確認_改回BuyLedger提供() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .empty, hasOwnAIKey: true))
        let settings = try SettingsScreen(app: app).open()
        let initialSource = settings.aiKeySource(waitingFor: "自己的金鑰")
        let editor = try settings.openAIKeyEditor()

        // When
        try editor.cancelClear()
        let canClearAfterCancel = editor.canClear
        try editor.confirmClear()
        let clearedSource = settings.aiKeySource(waitingFor: "BuyLedger 提供")
        let reopenedEditor = try settings.openAIKeyEditor()

        // Then
        XCTAssertEqual(initialSource, "自己的金鑰", "已經存過金鑰時一開始就使用自己的")
        XCTAssertTrue(canClearAfterCancel, "取消清除後應仍能清除")
        XCTAssertEqual(clearedSource, "BuyLedger 提供", "清除後金鑰列應改為由 BuyLedger 提供")
        XCTAssertFalse(reopenedEditor.canClear, "沒有自己的金鑰時不應顯示清除")
    }
}
