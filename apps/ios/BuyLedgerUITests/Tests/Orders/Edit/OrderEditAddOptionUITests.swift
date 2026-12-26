//
//  OrderEditAddOptionUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/10/17.
//

import XCTest

/// 訂單編輯表單新增來源與付款方式的 UI 測試
@MainActor
final class OrderEditAddOptionUITests: BLUITestCase {

    // spectra-scenario: option-picker / Add via the general alert
    /// 驗證從訂單來源選擇器新增 Pinkoi 後，選擇器關閉且表單選取新增的來源
    ///
    /// - Throws: 必要的 UI 操作或新增來源前置不成立時丟出 UITestError.stopped
    func testAddOrderSourceTapped_從訂單來源選擇器輸入名稱新增_關閉選擇器並選取新來源() throws {
        // Given
        // 新增的訂單來源名稱，以英文避免輸入法影響輸入
        let newOrderSource = "Pinkoi"
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        try edit.submitCustomerName()
        let picker = try edit.openSourcePicker()
        try picker.tapAdd()
        try picker.typeNewOptionName(newOrderSource)

        // When
        try picker.confirmAdd()

        // Then
        XCTAssertTrue(picker.rootElement.waitForDisappearance(), "送出後訂單來源選擇器未關閉")
        XCTAssertTrue(edit.waitUntilReady(), "送出後訂單表單未就緒，表單可能被關閉")
        XCTAssertTrue(edit.waitForSourceLabel(containing: newOrderSource), "訂單表單的訂單來源未選取新增的項目")
    }

    // spectra-scenario: order-editor-options / A payment method added from the picker is accepted by the current source
    // spectra-scenario: option-picker / Add a payment method via the editor sheet
    /// 驗證選蝦皮後新增無卡的 JKO Pay，選擇器列出該項且表單選取它，重開選擇器仍列出，代表已加入蝦皮接受的清單，
    /// 付款方式主檔的分類只有無卡
    ///
    /// - Throws: 必要的 UI 操作、返回選擇器或捨棄訂單的前置不成立時丟出 UITestError.stopped
    func testAddPaymentMethodTapped_從付款方式選擇器新增_回到選擇器且表單保留() throws {
        // Given
        // 新增的付款方式名稱，以英文避免輸入法影響輸入
        let newPaymentMethod = "JKO Pay"
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        try edit.submitCustomerName()
        try edit.openSourcePicker().selectOption(LookupSeedFixture.shopeeOrderSource)
        let picker = try edit.openPaymentPicker()
        let editor = try picker.tapAddPaymentMethod()
        try editor.typeName(newPaymentMethod)
        try editor.toggleCardless()

        // When
        try editor.tapSave()
        try requireCondition(editor.rootElement.waitForDisappearance(), in: app, "送出後付款方式編輯器未收起")
        try requireCondition(picker.waitUntilReady(), in: app, "送出後沒有回到付款方式選擇器")
        let hasNewPaymentMethod = picker.hasOption(newPaymentMethod)
        try picker.tapBack()

        // Then
        XCTAssertTrue(hasNewPaymentMethod, "新增的付款方式未出現在選擇器")
        XCTAssertTrue(edit.waitUntilReady(), "從選擇器返回後訂單表單未就緒")
        XCTAssertTrue(edit.waitForPaymentLabel(containing: newPaymentMethod), "訂單表單的付款方式未選取新增的項目")

        // When
        let reopenedPicker = try edit.openPaymentPicker()
        let isStillListed = reopenedPicker.hasOption(newPaymentMethod)

        // Then
        XCTAssertTrue(isStillListed, "重開付款方式選擇器後，新增的付款方式應仍在蝦皮接受的清單內")

        // When
        try reopenedPicker.tapBack()
        try edit.tapCancel()
        try app.tapAlertButton(label: "捨棄變更")
        try requireCondition(edit.rootElement.waitForDisappearance(), in: app, "捨棄訂單後編輯表單未關閉")
        let management = try LookupManagementScreen(app: app).open(.paymentMethods)
        _ = Polling.wait(timeout: 10) { // 逾時由下方預期值斷言判定
            management.paymentMethodClassification(named: newPaymentMethod) == "無卡"
        }

        // Then
        XCTAssertEqual(
            management.paymentMethodClassification(named: newPaymentMethod),
            "無卡",
            "只開無卡旗標新增的付款方式應保存為無卡，而且不是銀行匯款"
        )
    }
}
