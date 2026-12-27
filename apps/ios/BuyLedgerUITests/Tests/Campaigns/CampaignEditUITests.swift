//
//  CampaignEditUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/7/24.
//

import XCTest

/// 開團編輯與新增流程的 UI 測試
@MainActor
final class CampaignEditUITests: BLUITestCase {

    // MARK: - Properties

    /// 寫入失敗案例填入的開團名稱
    private let failedCampaignName = "失敗開團"

    /// 寫入失敗後表單上顯示的原因
    private let saveFailedMessage = "開團儲存失敗，請稍後再試。"

    /// 驗證空資料庫新增開團後，列表出現名稱相符的開團列
    ///
    /// - Throws: 開團畫面或新增表單未就緒時丟出測試錯誤
    func testSaveButtonTapped_新增開團並輸入名稱_列表出現開團() throws {
        // Given
        // 新增開團填入的名稱 (使用者資料，中英兩語言皆可輸入)
        let newCampaignName = "測試開團"
        let app = try launch(LaunchOptions(seed: .empty))
        let campaigns = try CampaignsScreen(app: app).open()
        let edit = try campaigns.tapAdd()
        try edit.typeName(newCampaignName)

        // When
        try edit.tapSave()

        // Then
        XCTAssertTrue(campaigns.waitUntilReady(), "儲存後開團列表未就緒")
        let newCampaignRow = campaigns.campaignRow(named: newCampaignName)
        XCTAssertTrue(
            newCampaignRow.waitForExistence(timeout: 10),
            "建立開團後列表沒有名稱為「\(newCampaignName)」的開團列"
        )
    }

    // spectra-scenario: campaign-write-ordering / A failed save keeps the form open
    // spectra-scenario: campaign-write-ordering / A failed save keeps the form open / failing save of a new campaign
    /// 驗證開團寫入失敗時表單留著輸入並顯示原因，沒有另外呈現提示
    ///
    /// - Throws: 開團畫面或新增表單未就緒時丟出測試錯誤
    func testSaveButtonTapped_開團寫入失敗_表單保留輸入並顯示原因() throws {
        // Given
        let app = try launch(
            LaunchOptions(
                seed: .empty,
                shouldFailCampaignWrites: true,
                shouldKeepViewAnimations: true
            )
        )
        let campaigns = try CampaignsScreen(app: app).open()
        let edit = try campaigns.tapAdd()
        try edit.typeName(failedCampaignName)

        // When
        try edit.tapSave()

        // Then
        XCTAssertTrue(edit.waitForProblem(saveFailedMessage), "開團寫入失敗後表單未顯示原因")
        XCTAssertEqual(edit.nameFieldValue(), failedCampaignName, "開團寫入失敗後應保留輸入的名稱")
        XCTAssertFalse(app.alertPresented(timeout: 0), "原因已顯示在表單上，不應另外呈現提示")
    }

    // spectra-scenario: shared-presentation-store / The save of a campaign form fails at a large text size
    /// 驗證輔助字級時失敗原因原本在畫面下方，儲存失敗後捲到看得到的位置
    ///
    /// - Throws: 開團畫面或新增表單未就緒時丟出測試錯誤
    func testSaveButtonTapped_輔助字級寫入失敗_原因捲到畫面內() throws {
        // Given
        let app = try launch(
            LaunchOptions(
                seed: .empty,
                contentSizeCategory: .accessibilityExtraLarge,
                shouldFailCampaignWrites: true
            )
        )
        let campaigns = try CampaignsScreen(app: app).open()
        let edit = try campaigns.tapAdd()
        try edit.typeName(failedCampaignName)
        let initialNameTop = edit.nameFieldTop

        // When
        try edit.tapSave()

        // Then
        XCTAssertTrue(edit.waitForProblem(saveFailedMessage), "開團寫入失敗後表單未顯示原因")
        XCTAssertTrue(edit.problemMessage.waitUntilHittable(), "失敗原因應捲到看得到的位置")
        XCTAssertLessThan(edit.nameFieldTop, initialNameTop, "表單應往下捲，名稱欄要往上移")
    }

    // spectra-scenario: campaign-write-ordering / A failed save keeps the form open
    // spectra-scenario: campaign-write-ordering / A failed save keeps the form open / failing save of a new campaign
    /// 驗證開團寫入失敗後捨棄表單，回到空列表且沒有加入失敗的開團
    ///
    /// - Throws: 新增表單、失敗原因或空狀態未就緒時丟出測試錯誤
    func testDiscardChanges_開團寫入失敗後捨棄_回到空列表且不含失敗開團() throws {
        // Given
        let app = try launch(
            LaunchOptions(
                seed: .empty,
                shouldFailCampaignWrites: true,
                shouldKeepViewAnimations: true
            )
        )
        let campaigns = try CampaignsScreen(app: app).open()
        let edit = try campaigns.tapAdd()
        try edit.typeName(failedCampaignName)
        try edit.tapSave()
        try requireCondition(
            edit.waitForProblem(saveFailedMessage),
            in: app,
            "開團寫入失敗後表單未顯示原因"
        )

        // When
        try edit.discardChanges()

        // Then
        XCTAssertFalse(app.alertPresented(timeout: 2), "捨棄表單後不應再呈現儲存失敗的提示")
        try assertEmptyState(BLAccessibilityID.Campaigns.listEmptyState, in: app)
        XCTAssertFalse(
            campaigns.campaignRow(named: failedCampaignName).exists,
            "儲存失敗的「\(failedCampaignName)」不應留在列表"
        )
    }

    // spectra-scenario: ui-test-launch-harness / Calendar authorisation denial is selectable
    /// 驗證行事曆權限被拒時，表單關閉後才說明原因；前往設定後通知收回，之後仍能再顯示通知
    ///
    /// - Throws: 開團畫面、表單或通知未就緒時丟出測試錯誤
    func testSaveButtonTapped_開啟提醒但行事曆權限被拒_表單關閉後顯示通知() throws {
        // Given
        let app = try launch(
            LaunchOptions(seed: .empty, calendarAccess: .denied, shouldKeepViewAnimations: true)
        )
        let campaigns = try CampaignsScreen(app: app).open()

        for name in ["提醒一團", "提醒二團"] {
            let edit = try campaigns.tapAdd()
            try edit.typeName(name)
            try edit.toggleReminder()

            // When
            try edit.tapSave()

            // Then
            try app.assertAlertMessage(contains: "需要行事曆權限", timeout: 10)
            XCTAssertFalse(edit.isDisplayed, "通知應在表單關閉後才出現")
            try app.tapAlertButton(label: "前往設定")
            XCTAssertTrue(app.alertDismissed(), "點前往設定後通知未收回")
            XCTAssertTrue(
                campaigns.campaignRow(named: name).waitForExistence(timeout: 10),
                "權限被拒時開團仍應保存"
            )
        }
    }

    /// 驗證新增開團表單的草稿與焦點在轉向後保留，轉回直向仍可續打
    ///
    /// - Throws: 開團分頁或編輯表單未就緒時丟出測試錯誤
    func testDraftName_輸入草稿後轉向往返_名稱與焦點保留且可續打() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .campaignsWithOrders))
        let campaigns = try CampaignsScreen(app: app).open()
        let edit = try campaigns.tapAdd()
        let draftName = "測試旋轉草稿團"
        try edit.typeName(draftName)

        // When
        try rotateToLandscape(app)

        // Then
        try requireCondition(edit.waitUntilReady(), in: app, "橫向後編輯表單未就緒")
        XCTAssertEqual(edit.nameFieldValue(), draftName, "橫向後名稱欄文字不符")
        XCTAssertTrue(edit.isNameFieldFocused(), "橫向後名稱欄失去鍵盤焦點")

        // When
        try rotateToPortrait(app)
        try requireCondition(edit.waitUntilReady(), in: app, "轉回直向後編輯表單未就緒")
        try edit.appendName("續")

        // Then
        XCTAssertEqual(edit.nameFieldValue(), "測試旋轉草稿團續", "續打後未讀回完整名稱")
        XCTAssertTrue(try edit.isSaveEnabled())
    }
}
