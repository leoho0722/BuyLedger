//
//  OrderEditPaymentMethodUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/16.
//

import XCTest

/// 訂單編輯付款方式列依訂單來源停用與列出接受清單的 UI 測試
@MainActor
final class OrderEditPaymentMethodUITests: BLUITestCase {

    // spectra-scenario: order-editor-options / No order source, no payment method
    /// 驗證新訂單尚未選訂單來源時，付款方式列停用並提示先選擇訂單來源
    ///
    /// - Throws: 必要的 UI 操作或付款方式列不存在時丟出 UITestError.stopped
    func testPaymentMethodPickerTapped_未選訂單來源_付款方式列停用並提示先選來源() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        try edit.dismissCustomerKeyboard()

        // When
        try edit.revealPaymentRow()
        let isPaymentRowEnabled = try edit.isPaymentRowEnabled()

        // Then
        XCTAssertFalse(isPaymentRowEnabled, "尚未選訂單來源時付款方式列應停用")
        XCTAssertTrue(edit.waitForPaymentLabel(containing: "請先選擇訂單來源"), "尚未選訂單來源時付款方式列應提示先選擇訂單來源")
    }

    // spectra-scenario: order-editor-options / The picker lists only accepted payment methods
    /// 驗證新訂單選蝦皮後，付款方式選擇器只列蝦皮接受的信用卡，不列蝦皮不接受的銀行轉帳
    ///
    /// - Throws: 必要的 UI 操作或選擇器未就緒時丟出 UITestError.stopped
    func testPaymentMethodPickerTapped_選蝦皮後開選擇器_只列接受的付款方式() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        try edit.dismissCustomerKeyboard()
        try edit.openSourcePicker().selectOption(LookupSeedFixture.shopeeOrderSource)

        // When
        let picker = try edit.openPaymentPicker()
        let hasCreditCard = picker.hasOption(LookupSeedFixture.creditCardPaymentMethod)
        let hasBankTransfer = picker.hasOption(
            LookupSeedFixture.bankTransferPaymentMethod,
            timeout: 0
        )

        // Then
        XCTAssertTrue(hasCreditCard, "蝦皮接受的信用卡應列在付款方式選擇器內")
        XCTAssertFalse(hasBankTransfer, "蝦皮不接受的銀行轉帳不應列在付款方式選擇器內")
    }
}
