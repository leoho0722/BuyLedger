//
//  OrderEditAddOptionUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/10/17.
//

import XCTest

/// 訂單編輯表單新增來源、類別、付款方式與對帳狀態的 UI 測試，也涵蓋從新增頁返回
@MainActor
final class OrderEditAddOptionUITests: BLUITestCase {

    // spectra-scenario: sheet-nested-presentation / Submitting a new option selects it and shows the order editor
    // spectra-scenario: standard-navigation-affordance / Adding an option with only a name from the order editor
    /// 驗證從訂單來源選擇器推入的新增頁送出 Pinkoi 後，回到表單且表單選取新增的來源
    ///
    /// - Throws: 必要的 UI 操作或新增來源前置不成立時丟出 UITestError.stopped
    func testAddOptionSubmitted_從訂單來源選擇器輸入名稱新增_回到表單並選取新來源() throws {
        // Given
        // 新增的訂單來源名稱，以英文避免輸入法影響輸入
        let newOrderSource = "Pinkoi"
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        try edit.pressReturnInCustomerField()
        let picker = try edit.openSourcePicker()
        let addOption = try picker.tapAdd()
        try addOption.typeName(newOrderSource)

        // When
        try addOption.tapConfirm()

        // Then
        XCTAssertTrue(addOption.rootElement.waitForDisappearance(), "送出後新增選項頁未收起")
        XCTAssertTrue(picker.rootElement.waitForDisappearance(), "送出後訂單來源選擇器未關閉")
        XCTAssertTrue(edit.waitUntilReady(), "送出後訂單表單未就緒，表單可能被關閉")
        XCTAssertTrue(edit.waitForSourceLabel(containing: newOrderSource), "訂單表單的訂單來源未選取新增的項目")
    }

    // spectra-scenario: order-editor-options / A payment method added from the picker is accepted by the current source
    // spectra-scenario: option-picker / Add a payment method via the editor sheet
    // spectra-scenario: sheet-nested-presentation / Adding a payment method pushes rather than stacking a third sheet
    // spectra-scenario: sheet-nested-presentation / Back returns to the editor form
    /// 驗證選蝦皮後新增無卡的 JKO Pay，回到表單且表單選取它；重開選擇器仍列出，代表已加入蝦皮接受的清單，
    /// 按返回回到表單時付款方式仍是它，付款方式主檔的分類只有無卡
    ///
    /// - Throws: 必要的 UI 操作、返回表單或捨棄訂單的前置不成立時丟出 UITestError.stopped
    func testAddOptionSubmitted_從付款方式選擇器新增_回到表單並選取新項目() throws {
        // Given
        // 新增的付款方式名稱，以英文避免輸入法影響輸入
        let newPaymentMethod = "JKO Pay"
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        try edit.pressReturnInCustomerField()
        try edit.openSourcePicker().selectOption(LookupSeedFixture.shopeeOrderSource)
        let picker = try edit.openPaymentPicker()
        let editor = try picker.tapAddPaymentMethod()
        // 疊成第三層 sheet 時編輯器是新堆疊的根畫面，不會有系統返回鍵
        let hasEditorBackButton = editor.waitForSystemBackButton()
        try editor.typeName(newPaymentMethod)
        try editor.toggleCardless()

        // When
        try editor.tapSave()
        try requireCondition(editor.rootElement.waitForDisappearance(), in: app, "送出後付款方式新增頁未收起")

        // Then
        XCTAssertTrue(hasEditorBackButton, "付款方式新增頁應推入訂單表單的導覽堆疊，不應疊成另一個 sheet")
        XCTAssertTrue(picker.rootElement.waitForDisappearance(), "送出後付款方式選擇器未關閉")
        XCTAssertTrue(edit.waitUntilReady(), "送出後訂單表單未就緒")
        XCTAssertTrue(edit.waitForPaymentLabel(containing: newPaymentMethod), "訂單表單的付款方式未選取新增的項目")

        // When
        let reopenedPicker = try edit.openPaymentPicker()
        let isListed = reopenedPicker.hasOption(newPaymentMethod)
        try reopenedPicker.tapBack()

        // Then
        XCTAssertTrue(isListed, "重開付款方式選擇器後，新增的付款方式應在蝦皮接受的清單內")
        XCTAssertTrue(edit.waitUntilReady(), "從選擇器返回後訂單表單未就緒")
        XCTAssertTrue(edit.waitForPaymentLabel(containing: newPaymentMethod), "返回後付款方式應仍是新增的項目")

        // When
        try edit.tapCancel()
        try app.tapAlertButton(label: "捨棄變更")
        try requireCondition(edit.rootElement.waitForDisappearance(), in: app, "捨棄訂單後編輯表單未關閉")
        let management = try LookupManagementScreen(app: app).open(.paymentMethods)
        _ = Polling().wait(timeout: 10) { // 逾時由下方預期值斷言判定
            management.paymentMethodClassification(named: newPaymentMethod) == "無卡"
        }

        // Then
        XCTAssertEqual(
            management.paymentMethodClassification(named: newPaymentMethod),
            "無卡",
            "只開無卡旗標新增的付款方式應保存為無卡，而且不是銀行匯款"
        )
    }

    /// 驗證從商品類別選擇器推入的新增頁送出後，回到表單且表單選取新增的類別
    ///
    /// - Throws: 必要的 UI 操作或新增類別前置不成立時丟出 UITestError.stopped
    func testAddOptionSubmitted_從商品類別選擇器輸入名稱新增_回到表單並選取新類別() throws {
        // Given
        // 新增的類別名稱，以英文避免輸入法影響輸入
        let newCategory = "Gadgets"
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        try edit.pressReturnInCustomerField()
        let picker = try edit.openCategoryPicker()
        let addOption = try picker.tapAdd()
        try addOption.typeName(newCategory)

        // When
        try addOption.tapConfirm()

        // Then
        XCTAssertTrue(addOption.rootElement.waitForDisappearance(), "送出後新增選項頁未收起")
        XCTAssertTrue(picker.rootElement.waitForDisappearance(), "送出後商品類別選擇器未關閉")
        XCTAssertTrue(edit.waitUntilReady(), "送出後訂單表單未就緒，表單可能被關閉")
        XCTAssertTrue(edit.waitForCategoryLabel(containing: newCategory), "訂單表單的商品類別未選取新增的項目")
    }

    // spectra-scenario: order-reconciliation-status / Add a reconciliation status from the picker
    /// 驗證以銀行轉帳付款時，從對帳狀態選擇器推入的新增頁送出後，回到表單且表單選取新增的狀態
    ///
    /// - Throws: 必要的 UI 操作或新增對帳狀態前置不成立時丟出 UITestError.stopped
    func testAddOptionSubmitted_從對帳狀態選擇器輸入名稱新增_回到表單並選取新狀態() throws {
        // Given
        // 新增的對帳狀態名稱，以英文避免輸入法影響輸入
        let newStatus = "Matched"
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        try edit.pressReturnInCustomerField()
        try edit.openSourcePicker().selectOption(LookupSeedFixture.instagramOrderSource)
        try edit.openPaymentPicker().selectOption(LookupSeedFixture.bankTransferPaymentMethod)
        let picker = try edit.openReconciliationPicker()
        let addOption = try picker.tapAdd()
        try addOption.typeName(newStatus)

        // When
        try addOption.tapConfirm()

        // Then
        XCTAssertTrue(addOption.rootElement.waitForDisappearance(), "送出後新增選項頁未收起")
        XCTAssertTrue(picker.rootElement.waitForDisappearance(), "送出後對帳狀態選擇器未關閉")
        XCTAssertTrue(edit.waitUntilReady(), "送出後訂單表單未就緒，表單可能被關閉")
        XCTAssertTrue(
            edit.waitForReconciliationLabel(containing: newStatus),
            "訂單表單的對帳狀態未選取新增的項目"
        )
    }

    // spectra-scenario: sheet-nested-presentation / Going back from the add form discards the input
    /// 驗證新增頁輸入名稱後按返回，不詢問就回到選擇器，選項沒有新增；重開新增頁時名稱是空的，
    /// 一路返回後表單沒有變更，可以直接關閉
    ///
    /// - Throws: 必要的 UI 操作或返回選擇器的前置不成立時丟出 UITestError.stopped
    func testTapBack_新增選項頁輸入名稱後返回_放棄輸入並回到選擇器() throws {
        // Given
        let abandonedCategory = "Gadgets"
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        let picker = try edit.openCategoryPicker()
        let addOption = try picker.tapAdd()
        try addOption.typeName(abandonedCategory)

        // When
        try addOption.tapBack()
        try requireCondition(
            addOption.rootElement.waitForDisappearance(),
            in: app,
            "按返回後新增選項頁未收起"
        )

        // Then
        XCTAssertTrue(picker.waitUntilReady(), "按返回後應停在商品類別選擇器")
        XCTAssertFalse(app.hasAlert(timeout: 0), "放棄輸入到一半的新選項時不應詢問")
        XCTAssertFalse(picker.hasOption(abandonedCategory, timeout: 0), "放棄的選項不應出現在選擇器")

        // When
        let reopened = try picker.tapAdd()
        let isNameEmpty = reopened.isNameEmpty
        try reopened.tapBack()
        try requireCondition(
            reopened.rootElement.waitForDisappearance(),
            in: app,
            "第二次按返回後新增選項頁未收起"
        )
        try picker.tapBack()
        try requireCondition(edit.waitUntilReady(), in: app, "從選擇器返回後訂單表單未就緒")
        try edit.tapCancel()

        // Then
        XCTAssertTrue(isNameEmpty, "重開新增頁時不應留下放棄的名稱")
        XCTAssertTrue(edit.rootElement.waitForDisappearance(), "沒有變更的訂單表單應直接關閉，不詢問")
    }

    // spectra-scenario: order-write-integrity / A write that fails after leaving the add form is reported
    /// 驗證寫入途中從新增頁返回、之後寫入失敗時，選擇器上方出現說明，按知道了後仍能新增與選取其他類別；寫完之前不能再新增
    ///
    /// - Throws: 必要的 UI 操作或失敗的說明未出現時丟出 UITestError.stopped
    /// - Note: 新增類別送出十秒後才失敗，期間按返回離開新增頁
    func testTapBack_寫入途中離開新增選項頁而失敗_選擇器上說明原因() throws {
        // Given
        let existingCategory = "生活雜貨"
        var options = LaunchOptions(seed: .lookupsOnly, language: .traditionalChinese)
        options.shouldStaggerCategoryWriteFailures = true
        let app = try launch(options)
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        let picker = try edit.openCategoryPicker()
        let addOption = try picker.tapAdd()
        try addOption.typeName("Gadgets")
        try addOption.tapConfirm()

        // When
        try addOption.tapBack()
        try requireCondition(
            addOption.rootElement.waitForDisappearance(),
            in: app,
            "寫入途中按返回後新增選項頁未收起"
        )
        let isAddEnabledWhileWriting = try picker.isAddEnabled()
        let isAlertPresentedWhileWriting = app.hasAlert(timeout: 0)

        // Then
        XCTAssertFalse(isAlertPresentedWhileWriting, "寫入結束之前不應出現失敗的說明")
        XCTAssertFalse(isAddEnabledWhileWriting, "寫完之前不應能再新增選項")
        try app.assertAlertMessage(contains: "剛才的選項新增失敗", timeout: 20)

        // When
        try app.tapAlertButton(label: "知道了")
        try requireCondition(app.waitForAlertDismissal(), in: app, "新增失敗的說明未關閉")
        let isAddEnabledAfterFailure = try picker.isAddEnabled()
        try picker.selectOption(existingCategory)

        // Then
        XCTAssertTrue(isAddEnabledAfterFailure, "寫入結束後應能再新增選項")
        XCTAssertTrue(
            edit.waitForCategoryLabel(containing: existingCategory),
            "關閉說明後應能照常選取其他類別"
        )
    }

    /// 驗證寫入途中一路返回表單時，寫完之前不能取消；失敗的說明在表單上方出現，按知道了後沒有變更的表單直接關閉
    ///
    /// - Throws: 必要的 UI 操作或失敗的說明未出現時丟出 UITestError.stopped
    /// - Note: 新增類別送出十秒後才失敗，期間連續返回兩次
    func testTapBack_寫入途中返回表單_寫完之前不能取消() throws {
        // Given
        var options = LaunchOptions(seed: .lookupsOnly, language: .traditionalChinese)
        options.shouldStaggerCategoryWriteFailures = true
        let app = try launch(options)
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        let picker = try edit.openCategoryPicker()
        let addOption = try picker.tapAdd()
        try addOption.typeName("Gadgets")
        try addOption.tapConfirm()

        // When
        try addOption.tapBack()
        try requireCondition(
            addOption.rootElement.waitForDisappearance(),
            in: app,
            "寫入途中按返回後新增選項頁未收起"
        )
        try picker.tapBack()
        try requireCondition(
            picker.rootElement.waitForDisappearance(),
            in: app,
            "按返回後類別選擇器未收起"
        )
        let isCancelEnabledWhileWriting = try edit.isCancelEnabled()
        let isAlertPresentedWhileWriting = app.hasAlert(timeout: 0)

        // Then
        XCTAssertFalse(isAlertPresentedWhileWriting, "讀取取消鈕時寫入應該還沒結束")
        XCTAssertFalse(isCancelEnabledWhileWriting, "寫完之前不應能取消訂單表單")
        try app.assertAlertMessage(contains: "剛才的選項新增失敗", timeout: 20)

        // When
        try app.tapAlertButton(label: "知道了")
        try requireCondition(app.waitForAlertDismissal(), in: app, "新增失敗的說明未關閉")
        try edit.tapCancel()

        // Then
        XCTAssertTrue(edit.rootElement.waitForDisappearance(), "沒有變更的訂單表單應直接關閉，不詢問")
    }
}
