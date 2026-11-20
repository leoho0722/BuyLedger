//
//  OrderSourceEditUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/11/18.
//

import XCTest

/// 訂單來源編輯表單的費用與接受的付款方式設定 UI 測試
@MainActor
final class OrderSourceEditUITests: BLUITestCase {

    // spectra-scenario: lookup-management / Configure a platform fee and an accepted payment method
    /// 驗證替「代購社團」加上平台手續費 3% 與信用卡金流手續費 2% 並儲存後，重新開啟表單仍顯示完整設定
    ///
    /// - Throws: 訂單來源管理頁或表單未就緒、輸入或儲存未完成時丟出測試錯誤
    func testSaveButtonTapped_設定自身與付款費用_重新進入仍顯示設定() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let management = try LookupManagementScreen(app: app).open(.orderSources)
        let form = try management.openOrderSourceEditor(named: "代購社團")
        try form.tapAddFee()
        try form.selectFeeItem("平台手續費", at: 0)
        try form.typeFeeValue("3", at: 0)
        try form.tapAddAcceptedPaymentMethod()
        try form.selectPaymentMethod("信用卡", at: 0)
        try form.tapAddPaymentFee(inAcceptedPaymentMethodAt: 0)
        try form.selectPaymentFeeItem("金流手續費", atPaymentFeeIndex: 0)
        try form.typePaymentFeeValue("2", atPaymentFeeIndex: 0)

        // When
        try form.tapSave()
        let reopened = try management.openOrderSourceEditor(named: "代購社團")

        // Then
        XCTAssertEqual(reopened.nameText, "代購社團", "儲存後名稱不應改變")
        XCTAssertEqual(reopened.feeItemSelection(at: 0), "平台手續費", "重新開啟後應顯示自身費用項目")
        XCTAssertEqual(reopened.feeValueText(at: 0), "3", "重新開啟後應顯示自身費用的比例")
        XCTAssertEqual(reopened.paymentMethodSelection(at: 0), "信用卡", "重新開啟後應顯示接受的付款方式")
        XCTAssertEqual(
            reopened.paymentFeeItemSelection(atPaymentFeeIndex: 0),
            "金流手續費",
            "重新開啟後應顯示信用卡的金流手續費"
        )
        XCTAssertEqual(
            reopened.paymentFeeValueText(atPaymentFeeIndex: 0),
            "2",
            "重新開啟後應顯示信用卡金流手續費比例"
        )
    }

    // spectra-scenario: lookup-management / iOS swipe-to-delete is retained
    /// 驗證開啟種子裡設定好的「蝦皮」，表單帶出平台手續費 5% 與接受的信用卡
    ///
    /// - Throws: 訂單來源管理頁或表單未就緒時丟出測試錯誤
    func testEditButtonTapped_編輯有設定的訂單來源_表單帶出既有費用與付款方式() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let management = try LookupManagementScreen(app: app).open(.orderSources)

        // When
        let form = try management.openOrderSourceEditor(named: "蝦皮")

        // Then
        XCTAssertEqual(form.nameText, "蝦皮", "表單應帶出訂單來源名稱")
        XCTAssertEqual(form.feeItemSelection(at: 0), "平台手續費", "表單應帶出自身費用項目")
        XCTAssertEqual(form.feeValueText(at: 0), "5", "表單應以百分比帶出自身費用")
        XCTAssertEqual(form.paymentMethodSelection(at: 0), "信用卡", "表單應帶出接受的付款方式")
        XCTAssertEqual(
            form.paymentFeeItemSelection(atPaymentFeeIndex: 0),
            "金流手續費",
            "表單應帶出信用卡的金流手續費"
        )
        XCTAssertEqual(form.paymentFeeValueText(atPaymentFeeIndex: 0), "2", "表單應以百分比帶出信用卡金流手續費")
    }
}
