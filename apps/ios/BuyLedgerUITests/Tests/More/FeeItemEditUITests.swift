//
//  FeeItemEditUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/11/18.
//

import XCTest

/// 費用項目編輯表單的新增、驗證與改名撞名流程 UI 測試
@MainActor
final class FeeItemEditUITests: BLUITestCase {

    // spectra-scenario: lookup-management / Add a fee item
    /// 驗證新增比例 30% 的「代付運費」並儲存後，清單副標明確顯示算法與數值
    ///
    /// - Throws: 費用項目管理頁或表單未就緒、輸入或儲存未完成時丟出測試錯誤
    func testSaveButtonTapped_新增比例費用項目_清單顯示算法與數值() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let management = try LookupManagementScreen(app: app).open(.feeItems)
        let form = try management.tapAddFeeItem()
        try form.selectRateCalculation()
        // 下半的數字欄先處理，名稱欄的鍵盤升起後會蓋住它
        try form.typeDefaultValue("30")
        try form.typeName("代付運費")

        // When
        try form.tapSave()

        // Then
        if !form.waitUntilClosed() {
            failWithDiagnostics(in: app, "儲存後費用項目表單未關閉")
        }
        if !management.itemRow(named: "代付運費").waitForExistence(timeout: 10) {
            failWithDiagnostics(in: app, "儲存後清單沒有「代付運費」")
        }
        XCTAssertEqual(
            try requireValue(management.itemValue(named: "代付運費"), in: app, "費用項目副標題未出現"),
            "比例 30%",
            "清單副標題應顯示比例算法與 30%"
        )
        XCTAssertEqual(
            try requireValue(management.itemCountHeaderLabel, in: app, "清單標題未出現"),
            "目前已建立 5 項",
            "新增後標題筆數應為 5"
        )
    }

    // spectra-scenario: lookup-management / Add a fee item
    // spectra-scenario: lookup-management / iOS swipe-to-delete is retained
    /// 驗證新增固定金額 30 且自動帶入新訂單的「代付運費」後，重新開啟表單仍是同樣的設定
    ///
    /// - Throws: 費用項目管理頁或表單未就緒、輸入或儲存未完成時丟出測試錯誤
    func testEditButtonTapped_重新開啟剛新增的費用項目_帶出儲存的設定() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let management = try LookupManagementScreen(app: app).open(.feeItems)
        let form = try management.tapAddFeeItem()
        // 下半的數字欄與開關先處理，名稱欄的鍵盤升起後會蓋住它們
        try form.typeDefaultValue("30")
        try form.toggleAppliesToNewOrders()
        try form.typeName("代付運費")
        try form.tapSave()
        try requireCondition(form.waitUntilClosed(), in: app, "儲存後費用項目表單未關閉")

        // When
        let reopened = try management.openFeeItemEditor(named: "代付運費")

        // Then
        XCTAssertEqual(reopened.nameText, "代付運費", "重新開啟後名稱應保留")
        XCTAssertEqual(reopened.valueText, "30", "重新開啟後固定金額應保留")
        XCTAssertEqual(try reopened.isAppliesToNewOrdersOn(), true, "重新開啟後自動帶入新訂單應保留")
    }

    /// 驗證比例輸入 3.666 儲存後，重新開啟表單顯示 3.67，沒有改動時取消直接關閉，不出現捨棄確認
    ///
    /// - Note: 欄位本來就只顯示兩位小數，保存的數值由共用模組的 `FeeItemFormTest` 驗證
    /// - Throws: 費用項目管理頁或表單未就緒、輸入或儲存未完成時丟出測試錯誤
    func testCancelButtonTapped_比例輸入三位小數後重新開啟_顯示兩位且直接關閉() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let management = try LookupManagementScreen(app: app).open(.feeItems)
        let form = try management.tapAddFeeItem()
        try form.selectRateCalculation()
        // 下半的數字欄先處理，名稱欄的鍵盤升起後會蓋住它
        try form.typeDefaultValue("3.666")
        try form.typeName("海外手續費")
        try form.tapSave()
        try requireCondition(form.waitUntilClosed(), in: app, "儲存後費用項目表單未關閉")
        let reopened = try management.openFeeItemEditor(named: "海外手續費")
        let reopenedValueText = reopened.valueText

        // When
        try reopened.tapCancel()

        // Then
        XCTAssertEqual(reopenedValueText, "3.67", "重新開啟後比例應為捨入後的 3.67")
        XCTAssertTrue(reopened.waitUntilClosed(), "沒有改動時取消應直接關閉表單")
        XCTAssertEqual(app.alerts.count, 0, "沒有改動時不應出現捨棄確認")
    }

    // spectra-scenario: lookup-management / Invalid values keep the editor open
    /// 驗證比例輸入 120 後儲存，表單保持開啟並說明比例須介於 0% 至 100%，清單沒有新增
    ///
    /// - Throws: 費用項目管理頁或表單未就緒、輸入或儲存未完成時丟出測試錯誤
    func testSaveButtonTapped_比例超出範圍_表單保持開啟並說明範圍() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let management = try LookupManagementScreen(app: app).open(.feeItems)
        let form = try management.tapAddFeeItem()
        try form.selectRateCalculation()
        // 下半的數字欄先處理，名稱欄的鍵盤升起後會蓋住它
        try form.typeDefaultValue("120")
        try form.typeName("跨境手續費")

        // When
        try form.tapSave()

        // Then
        XCTAssertTrue(
            Polling().wait(timeout: 10) { form.rejectionMessageText != nil },
            "儲存被擋下後表單沒有顯示原因"
        )
        XCTAssertEqual(form.rejectionMessageText, "比例須介於 0% 至 100% 之間", "原因應說明比例範圍")
        XCTAssertEqual(form.presentedRootCount, 1, "被擋下後表單應維持開啟且只有一層")
    }

    // spectra-scenario: shared-presentation-store / The save of a lookup form fails at a large text size
    /// 驗證輔助字級時失敗原因原本在畫面下方，儲存失敗後捲到看得到的位置
    ///
    /// - Throws: 費用項目管理頁或表單未就緒、輸入或儲存未完成時丟出測試錯誤
    func testSaveButtonTapped_輔助字級寫入失敗_原因捲到畫面內() throws {
        // Given
        let app = try launch(
            LaunchOptions(
                seed: .lookupsOnly,
                contentSizeCategory: .accessibilityExtraLarge,
                shouldFailLookupWrites: true
            )
        )
        let management = try LookupManagementScreen(app: app).open(.feeItems)
        let form = try management.tapAddFeeItem()
        try form.typeName("代付運費")
        let initialNameTop = form.nameFieldTop

        // When
        try form.tapSave()

        // Then
        XCTAssertTrue(
            management.waitForFormProblem("新增失敗，請稍後再試。"),
            "新增失敗後表單沒有顯示原因"
        )
        XCTAssertTrue(
            management.formProblemMessage.waitUntilHittable(),
            "失敗原因應捲到看得到的位置"
        )
        XCTAssertLessThan(form.nameFieldTop, initialNameTop, "表單應往下捲，名稱欄要往上移")
    }

    /// 驗證費用項目改名成既有名稱時，只出現一個確認框，且三個動作是兩種合併與取消
    ///
    /// - Throws: 費用項目管理頁或表單未就緒、輸入或儲存未完成時丟出測試錯誤
    func testSaveButtonTapped_費用項目改名撞名_呈現單一確認框與三個動作() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let management = try LookupManagementScreen(app: app).open(.feeItems)
        let form = try management.openFeeItemEditor(named: "金流手續費")
        try form.typeName("平台手續費")

        // When
        try form.tapSave()

        // Then
        try app.assertAlertMessage(contains: "已有同名的費用項目", timeout: 10)
        XCTAssertEqual(app.alerts.count, 1, "改名撞名只應出現一個確認框")
        XCTAssertEqual(
            Set(form.alertButtonLabels),
            ["合併並保留既有設定", "合併並改用新設定", "取消"],
            "確認框的動作應是兩種合併與取消"
        )
    }

    // spectra-scenario: lookup-management / Declining the merge changes nothing
    /// 驗證費用項目改名撞名時在確認框選取消，表單留著且不寫入，離開表單後兩筆費用項目都保留
    ///
    /// - Throws: 費用項目管理頁或表單未就緒、確認框或捨棄流程未完成時丟出測試錯誤
    func testTapAlertButton_合併確認選取消_兩筆費用項目都保留() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let management = try LookupManagementScreen(app: app).open(.feeItems)
        let form = try management.openFeeItemEditor(named: "金流手續費")
        try form.typeName("平台手續費")
        try form.tapSave()
        try app.assertAlertMessage(contains: "已有同名的費用項目", timeout: 10)

        // When
        try app.tapAlertButton(label: "取消")

        // Then
        if !app.waitForAlertDismissal() {
            failWithDiagnostics(in: app, "選取消後合併確認框未收回")
        }
        XCTAssertEqual(form.presentedRootCount, 1, "選取消後表單應維持開啟")
        XCTAssertEqual(form.nameText, "平台手續費", "選取消後表單草稿應保留")

        // When
        try form.tapCancel()
        try app.tapAlertButton(label: "捨棄變更")

        // Then
        if !form.waitUntilClosed() {
            failWithDiagnostics(in: app, "確認捨棄後費用項目表單未關閉")
        }
        XCTAssertTrue(
            management.itemRow(named: "金流手續費").waitForExistence(timeout: 5),
            "沒有合併時清單應保留「金流手續費」"
        )
        XCTAssertTrue(
            management.itemRow(named: "平台手續費").waitForExistence(timeout: 5),
            "沒有合併時清單應保留「平台手續費」"
        )
        XCTAssertEqual(
            try requireValue(management.itemCountHeaderLabel, in: app, "清單標題未出現"),
            "目前已建立 4 項",
            "沒有合併時標題筆數應維持 4"
        )
    }

    /// 驗證改名撞名時選「合併並保留既有設定」，只剩一筆，預設值維持既有的 0%
    ///
    /// - Throws: 費用項目管理頁、表單或確認框未就緒時丟出測試錯誤
    func testTapAlertButton_合併並保留既有設定_只剩一筆且預設值不變() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let management = try requestFeeItemMerge(in: app)

        // When
        try app.tapAlertButton(label: "合併並保留既有設定")

        // Then
        try assertMergedFeeItem(in: management, value: "比例 0%")
    }

    /// 驗證改名撞名時選「合併並改用新設定」，只剩一筆，預設值改成輸入的 5%
    ///
    /// - Throws: 費用項目管理頁、表單或確認框未就緒時丟出測試錯誤
    func testTapAlertButton_合併並改用新設定_只剩一筆且採用輸入的預設值() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let management = try requestFeeItemMerge(in: app)

        // When
        try app.tapAlertButton(label: "合併並改用新設定")

        // Then
        try assertMergedFeeItem(in: management, value: "比例 5%")
    }
}

// MARK: - Private Method

private extension FeeItemEditUITests {

    /// 把「金流手續費」改名為「平台手續費」、預設值改成 5% 後儲存，等到合併確認框出現
    ///
    /// - Parameter app: 以 `lookupsOnly` 種子啟動的 App
    /// - Returns: 表單下方的費用項目管理頁
    /// - Throws: 管理頁、表單或確認框未就緒時丟出測試錯誤
    func requestFeeItemMerge(in app: XCUIApplication) throws -> LookupManagementScreen {
        let management = try LookupManagementScreen(app: app).open(.feeItems)
        let form = try management.openFeeItemEditor(
            named: LookupSeedFixture.paymentProcessingFeeItem
        )
        // 下半的數字欄先處理，名稱欄的鍵盤升起後會蓋住它
        try form.typeDefaultValue("5")
        try form.typeName(LookupSeedFixture.platformFeeItem)
        try form.tapSave()
        try app.assertAlertMessage(contains: "已有同名的費用項目", timeout: 10)
        return management
    }

    /// 確認合併後表單關閉、只剩「平台手續費」一筆，而且是預期的設定
    ///
    /// - Parameters:
    ///   - management: 費用項目管理頁
    ///   - value: 預期的清單副標題
    /// - Throws: 清單標題未出現時丟出測試錯誤
    func assertMergedFeeItem(in management: LookupManagementScreen, value: String) throws {
        let form = FeeItemEditScreen(app: management.app)
        if !form.waitUntilClosed() {
            failWithDiagnostics(in: management.app, "合併後費用項目表單未關閉")
        }
        XCTAssertTrue(
            management.itemRow(named: LookupSeedFixture.paymentProcessingFeeItem)
                .waitForDisappearance(timeout: 10),
            "合併後清單仍有「金流手續費」"
        )
        XCTAssertEqual(
            try requireValue(management.itemCountHeaderLabel, in: management.app, "清單標題未出現"),
            "目前已建立 3 項",
            "合併後標題筆數應為 3"
        )
        XCTAssertEqual(
            management.itemValue(named: LookupSeedFixture.platformFeeItem),
            value,
            "合併後「平台手續費」的設定不符合選擇的合併方式"
        )
    }
}
