//
//  OrderEditFeesUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/16.
//

import XCTest

/// 訂單編輯選訂單來源與付款方式帶入費用、換訂單來源與其他成本區加入刪除費用的 UI 測試
@MainActor
final class OrderEditFeesUITests: BLUITestCase {

    /// 驗證新訂單選蝦皮後，費用清單帶入 5.00 的平台手續費，新訂單自動帶入的刷卡手續費 1.50 保留
    ///
    /// - Throws: 必要的 UI 操作或費用列不存在時丟出 UITestError.stopped
    func testOrderSourceSelected_選蝦皮_帶入平台手續費() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        try edit.dismissCustomerKeyboard()

        // When
        try edit.openSourcePicker().selectOption(LookupSeedFixture.shopeeOrderSource)
        try edit.revealFee(named: LookupSeedFixture.platformFeeItem)
        _ = Polling().wait(timeout: 3) {
            edit.feeValue(named: LookupSeedFixture.platformFeeItem, timeout: 0) == "5.00"
        }
        let platformFee = edit.feeValue(named: LookupSeedFixture.platformFeeItem)
        try edit.revealFee(named: LookupSeedFixture.cardFeeItem)
        let cardFee = edit.feeValue(named: LookupSeedFixture.cardFeeItem)

        // Then
        XCTAssertEqual(platformFee, "5.00", "蝦皮收取的平台手續費為 5%")
        XCTAssertEqual(cardFee, "1.50", "選訂單來源不應移除新訂單自動帶入的刷卡手續費")
    }

    // spectra-scenario: order-fee-items / Selecting the order source and payment method brings in their fees
    /// 驗證新訂單依序選蝦皮與信用卡後，費用清單有平台手續費 5.00、金流手續費 2.00 與刷卡手續費 1.50
    ///
    /// - Throws: 必要的 UI 操作或費用列不存在時丟出 UITestError.stopped
    func testPaymentMethodSelected_選蝦皮後選信用卡_帶入平台與金流手續費() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        try edit.dismissCustomerKeyboard()
        try edit.openSourcePicker().selectOption(LookupSeedFixture.shopeeOrderSource)

        // When
        try edit.openPaymentPicker().selectOption(LookupSeedFixture.creditCardPaymentMethod)
        try edit.revealFee(named: LookupSeedFixture.paymentProcessingFeeItem)
        _ = Polling().wait(timeout: 3) {
            edit.feeValue(named: LookupSeedFixture.paymentProcessingFeeItem, timeout: 0) == "2.00"
        }
        let paymentFee = edit.feeValue(named: LookupSeedFixture.paymentProcessingFeeItem)
        try edit.revealFee(named: LookupSeedFixture.platformFeeItem)
        let platformFee = edit.feeValue(named: LookupSeedFixture.platformFeeItem)
        try edit.revealFee(named: LookupSeedFixture.cardFeeItem)
        let cardFee = edit.feeValue(named: LookupSeedFixture.cardFeeItem)

        // Then
        XCTAssertEqual(paymentFee, "2.00", "蝦皮接受信用卡時的金流手續費為 2%")
        XCTAssertEqual(platformFee, "5.00", "選付款方式不應改動訂單來源帶入的平台手續費")
        XCTAssertEqual(cardFee, "1.50", "選付款方式不應移除新訂單自動帶入的刷卡手續費")
    }

    // spectra-scenario: order-fee-items / Switching between sources
    // spectra-scenario: order-fee-items / Switching between sources / order source switches
    /// 驗證蝦皮加信用卡的新訂單換到官方網站後，付款方式保留信用卡，金流手續費改為 2.75，平台手續費移除
    ///
    /// - Throws: 必要的 UI 操作或費用列不存在時丟出 UITestError.stopped
    func testOrderSourceSelected_信用卡訂單換到官方網站_保留付款方式並改用官方網站的金流手續費() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        try edit.dismissCustomerKeyboard()
        try edit.openSourcePicker().selectOption(LookupSeedFixture.shopeeOrderSource)
        try edit.openPaymentPicker().selectOption(LookupSeedFixture.creditCardPaymentMethod)
        try requireCondition(
            edit.waitForPaymentLabel(containing: LookupSeedFixture.creditCardPaymentMethod),
            in: app,
            "前置的付款方式應為信用卡"
        )

        // When
        try edit.openSourcePicker().selectOption(LookupSeedFixture.officialSiteOrderSource)
        let hasKeptPaymentMethod = edit.waitForPaymentLabel(
            containing: LookupSeedFixture.creditCardPaymentMethod
        )
        try edit.revealFeeWithRowsAbove(named: LookupSeedFixture.paymentProcessingFeeItem)
        _ = Polling().wait(timeout: 3) {
            edit.feeValue(named: LookupSeedFixture.paymentProcessingFeeItem, timeout: 0) == "2.75"
        }
        let paymentFee = edit.feeValue(named: LookupSeedFixture.paymentProcessingFeeItem)
        // 平台手續費原本緊接在金流手續費上方，金流手續費落在表單下半部時上方的列必在畫面內
        let isPlatformFeeRemoved = edit.feeValueField(named: LookupSeedFixture.platformFeeItem)
            .waitForDisappearance()
        try edit.revealFee(named: LookupSeedFixture.cardFeeItem)
        let cardFee = edit.feeValue(named: LookupSeedFixture.cardFeeItem)

        // Then
        XCTAssertTrue(hasKeptPaymentMethod, "官方網站接受信用卡，換訂單來源後付款方式應保留")
        XCTAssertEqual(paymentFee, "2.75", "金流手續費應換成官方網站接受信用卡的 2.75%")
        XCTAssertTrue(isPlatformFeeRemoved, "官方網站沒有來源費用，原本蝦皮帶入的平台手續費應移除")
        XCTAssertEqual(cardFee, "1.50", "來源為其他的刷卡手續費換訂單來源後應保留")
    }

    // spectra-scenario: order-editor-options / A payment method cleared by a source change must be chosen again
    /// 驗證蝦皮信用卡的既有訂單換到只接受銀行轉帳的 Instagram 後顯示請選擇且不能存檔，重選銀行轉帳存檔後訂單為 Instagram 與銀行轉帳
    ///
    /// - Throws: 必要的 UI 操作或前置條件失敗時丟出 UITestError.stopped
    func testOrderSourceSelected_信用卡訂單換到Instagram_重選付款方式後才能存檔() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .minimalOrders))
        let edit = try OrdersScreen(app: app).open()
            .tapOrder(orderID: OrdersSeedFixture.minimalOrderID)
            .openEdit()
        try edit.revealPaymentRow()
        try requireCondition(
            edit.waitForPaymentLabel(containing: LookupSeedFixture.creditCardPaymentMethod),
            in: app,
            "前置的既有訂單付款方式應為信用卡"
        )
        let isSaveEnabledBefore = try edit.isSaveEnabled()
        try requireCondition(isSaveEnabledBefore, in: app, "前置的既有訂單未修改時應可存檔")

        // When
        try edit.openSourcePicker().selectOption(LookupSeedFixture.instagramOrderSource)
        try edit.revealPaymentRow()
        let hasPlaceholder = edit.waitForPaymentLabel(containing: "請選擇")
        let isSaveEnabledAfterSwitch = try edit.isSaveEnabled()

        // Then
        XCTAssertTrue(hasPlaceholder, "Instagram 不接受信用卡，付款方式清空後列應顯示請選擇")
        XCTAssertFalse(isSaveEnabledAfterSwitch, "重新選付款方式之前不能存檔")

        // When
        try edit.openPaymentPicker().selectOption(LookupSeedFixture.bankTransferPaymentMethod)
        let hasBankTransfer = edit.waitForPaymentLabel(
            containing: LookupSeedFixture.bankTransferPaymentMethod
        )

        // Then
        XCTAssertTrue(hasBankTransfer, "重新選取後付款方式列應顯示銀行轉帳")
        XCTAssertTrue(edit.waitForSaveEnabled(), "重新選付款方式後存檔鈕應恢復可用")

        // When
        try edit.tapSave()
        try requireCondition(
            edit.rootElement.waitForDisappearance(timeout: 10),
            in: app,
            "重選付款方式並存檔後編輯表單未關閉"
        )
        let detail = OrderDetailScreen(app: app)
        try requireCondition(detail.waitUntilReady(), in: app, "存檔後詳情頁未就緒")
        let reopened = try detail.openEdit()
        let hasSavedSource = reopened.waitForSourceLabel(
            containing: LookupSeedFixture.instagramOrderSource
        )
        try reopened.revealPaymentRow()
        let hasSavedPaymentMethod = reopened.waitForPaymentLabel(
            containing: LookupSeedFixture.bankTransferPaymentMethod
        )

        // Then
        XCTAssertTrue(hasSavedSource, "存檔後重新開啟的訂單來源應為 Instagram")
        XCTAssertTrue(hasSavedPaymentMethod, "存檔後重新開啟的付款方式應為銀行轉帳")
    }

    // spectra-scenario: order-editor-options / Adding an other cost offers only fee items not yet on the order
    /// 驗證新訂單已有刷卡手續費時，新增費用選擇器不列刷卡手續費，選包材費後加入預設值 30 的包材費
    ///
    /// - Throws: 必要的 UI 操作或選擇器未就緒時丟出 UITestError.stopped
    func testFeeItemSelected_其他成本區加入包材費_選擇器排除已有項目並帶入預設值() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        try edit.dismissCustomerKeyboard()

        // When
        let picker = try edit.openFeeItemPicker()
        let hasPackagingFee = picker.hasOption(LookupSeedFixture.packagingFeeItem)
        let hasCardFee = picker.hasOption(LookupSeedFixture.cardFeeItem, timeout: 0)
        try picker.selectOption(LookupSeedFixture.packagingFeeItem)
        try edit.revealFee(named: LookupSeedFixture.packagingFeeItem)
        _ = Polling().wait(timeout: 3) {
            edit.feeValue(named: LookupSeedFixture.packagingFeeItem, timeout: 0) == "30"
        }
        let packagingFee = edit.feeValue(named: LookupSeedFixture.packagingFeeItem)

        // Then
        XCTAssertTrue(hasPackagingFee, "尚未在訂單上的包材費應列在選擇器內")
        XCTAssertFalse(hasCardFee, "已在訂單上的刷卡手續費不應再列在選擇器內")
        XCTAssertEqual(packagingFee, "30", "加入的包材費應帶入預設值 30")
    }

    /// 驗證向左滑動刪除其他成本區的包材費後，該費用列從表單消失
    ///
    /// - Throws: 必要的 UI 操作或費用列不存在時丟出 UITestError.stopped
    func testFeeDeleted_滑動刪除包材費_費用列消失() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        try edit.dismissCustomerKeyboard()
        try edit.addOtherCost(named: LookupSeedFixture.packagingFeeItem)
        try edit.revealFee(named: LookupSeedFixture.packagingFeeItem)
        try requireCondition(
            edit.feeValue(named: LookupSeedFixture.packagingFeeItem) == "30",
            in: app,
            "前置的包材費應先顯示預設值 30"
        )

        // When
        try edit.deleteFee(named: LookupSeedFixture.packagingFeeItem)

        // Then
        XCTAssertTrue(
            edit.feeRow(named: LookupSeedFixture.packagingFeeItem).waitForDisappearance(),
            "刪除後包材費的費用列應從表單消失"
        )
    }
}
