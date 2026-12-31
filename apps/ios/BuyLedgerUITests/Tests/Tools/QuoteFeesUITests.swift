//
//  QuoteFeesUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/16.
//

import XCTest

/// 報價頁選訂單來源與付款方式帶入費用，以及目標毛利達到上限時的說明與建議售價的 UI 測試
@MainActor
final class QuoteFeesUITests: BLUITestCase {

    // spectra-scenario: quote-pricing-formula / Selecting a source and payment method brings in their fees
    /// 驗證選蝦皮與信用卡後，費用清單帶入平台手續費 5.00 與金流手續費 2.00，輸入本金 9700 後建議售價為 $250
    ///
    /// - Throws: 選擇列、費用數值欄或建議售價元素不存在時丟出 UITestError.stopped
    func testOrderSourceSelected_選蝦皮與信用卡_帶入費用並算出建議售價() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let quote = try QuoteScreen(app: app).open()

        // When
        try selectSourceAndPaymentMethod(quote)
        try quote.typePrincipal("9700")

        // Then
        let sourceRowText = try requireValue(quote.orderSourceRowText(), in: app, "訂單來源列不存在")
        XCTAssertTrue(sourceRowText.contains(LookupSeedFixture.shopeeOrderSource), "訂單來源列應顯示蝦皮")
        let paymentRowText = try requireValue(quote.paymentMethodRowText(), in: app, "付款方式列不存在")
        XCTAssertTrue(
            paymentRowText.contains(LookupSeedFixture.creditCardPaymentMethod),
            "付款方式列應顯示信用卡"
        )
        let platformFee = try requireValue(
            quote.feeValueFieldValue(named: LookupSeedFixture.platformFeeItem),
            in: app,
            "選蝦皮後費用清單沒有平台手續費的數值欄"
        )
        XCTAssertEqual(platformFee, "5.00", "蝦皮的平台手續費為 5%")
        let paymentFee = try requireValue(
            quote.feeValueFieldValue(named: LookupSeedFixture.paymentProcessingFeeItem),
            in: app,
            "選信用卡後費用清單沒有金流手續費的數值欄"
        )
        XCTAssertEqual(paymentFee, "2.00", "蝦皮接受信用卡時的金流手續費為 2%")
        // 本金換算後加計刷卡手續費 1.5%，再除以可用比例 0.93 (1 - 5% - 2%)，進位到 10 元
        let suggestedPrice = try requireValue(
            quote.suggestedPriceValue(),
            in: app,
            "輸入本金後建議售價元素不存在"
        )
        XCTAssertEqual(suggestedPrice, "$250", "9700 KRW 的建議售價應為 $250")
    }

    // spectra-scenario: quote-pricing-formula / Reaching the bound produces an explanation, not a number
    /// 驗證目標毛利達到 93% 上限時不顯示建議售價並顯示說明，降回 50% 後說明收起並恢復建議售價 $530
    ///
    /// - Throws: 必要的 UI 操作或前置條件失敗時丟出 UITestError.stopped
    func testTypeTargetMargin_達到上限後降回_先顯示說明再恢復數字() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let quote = try QuoteScreen(app: app).open()
        try selectSourceAndPaymentMethod(quote)
        try quote.typePrincipal("9700")
        let priceBeforeMargin = quote.suggestedPriceValue()
        try requireCondition(
            priceBeforeMargin == "$250",
            in: app,
            "毛利為 0 時建議售價應為 $250 (實際：\(String(describing: priceBeforeMargin)))"
        )

        // When
        try quote.typeTargetMargin("93")

        // Then
        _ = Polling().wait(timeout: 3) {
            quote.suggestedPriceValue(timeout: 0) == "—"
        }
        XCTAssertEqual(quote.suggestedPriceValue(), "—", "毛利達到上限時不應顯示建議售價")
        XCTAssertEqual(
            quote.marginLimitMessageLabel(),
            "目標毛利加上抽成比例必須低於 100% 才能計算建議售價。",
            "毛利達到上限時應顯示可用比例用盡的說明"
        )

        // When
        try quote.typeTargetMargin("50")

        // Then
        _ = Polling().wait(timeout: 3) {
            quote.suggestedPriceValue(timeout: 0) == "$530"
        }
        XCTAssertTrue(quote.waitForMarginLimitMessageDisappearance(), "降回上限以下後說明應收起")
        XCTAssertEqual(quote.suggestedPriceValue(), "$530", "毛利 50% 時建議售價應為 $530")
    }
}

// MARK: - Private Method

private extension QuoteFeesUITests {

    /// 依序選蝦皮為訂單來源、信用卡為付款方式，等帶入的費用與付款方式列更新
    ///
    /// - Parameters:
    ///   - quote: 已就緒的報價頁
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 選擇器未就緒或選項不存在時丟出 UITestError.stopped
    func selectSourceAndPaymentMethod(
        _ quote: QuoteScreen,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let sourcePicker = try quote.openOrderSourcePicker(file: file, line: line)
        try sourcePicker.selectOption(LookupSeedFixture.shopeeOrderSource, file: file, line: line)
        let paymentPicker = try quote.openPaymentMethodPicker(file: file, line: line)
        try paymentPicker.selectOption(
            LookupSeedFixture.creditCardPaymentMethod,
            file: file,
            line: line
        )
    }
}
