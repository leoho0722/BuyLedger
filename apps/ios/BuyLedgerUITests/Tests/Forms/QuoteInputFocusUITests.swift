//
//  QuoteInputFocusUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/11/5.
//

import XCTest

/// 報價欄位聚焦後取代輸入、還原與即時試算的 UI 測試
@MainActor
final class QuoteInputFocusUITests: BLUITestCase {

    // spectra-scenario: text-input-ergonomics / Typing replaces an existing value
    /// 驗證本金 2500 聚焦後再從左側點入輸入「1000」，欄位值為「1000」，建議售價更新為「$30」，不保留原文
    ///
    /// - Throws: 必要的 UI 操作或前置條件失敗時丟出 UITestError.stopped
    func testFocusFieldFromLeft_既有本金重新輸入_取代原值並更新售價() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .empty))
        let quote = try QuoteScreen(app: app).open()
        try preparePrincipal(in: quote)

        // When
        try quote.focusFieldFromLeft(quote.principalField)
        quote.principalField.typeText("1000")

        // Then
        _ = Polling().wait(timeout: 3) {
            quote.principalFieldValue() == "1000" && quote.suggestedPriceValue() == "$30"
        }
        XCTAssertEqual(quote.principalFieldValue(), "1000", "重新聚焦後應以新本金取代原值")
        XCTAssertEqual(quote.suggestedPriceValue(), "$30", "本金 1000 的建議售價應為 $30")
    }

    // spectra-scenario: text-input-ergonomics / Moving focus between quote fields also clears
    /// 驗證本金仍聚焦時直接點當地運費，輸入取代運費原值且本金保留
    ///
    /// - Throws: 必要的 UI 操作或前置條件失敗時丟出 UITestError.stopped
    func testFocusFieldFromLeft_本金直接換到運費_運費清空後輸入且本金不變() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .empty))
        let quote = try QuoteScreen(app: app).open()
        try quote.focusFieldFromLeft(quote.localShippingField)
        quote.localShippingField.typeText("30")
        try quote.dismissKeyboard(for: quote.localShippingField)
        _ = Polling().wait(timeout: 3) {
            quote.localShippingFieldValue() == "30"
        }
        try requireCondition(
            quote.localShippingFieldValue() == "30",
            in: app,
            "前置當地運費必須先是 30 (實際：\(String(describing: quote.localShippingFieldValue())))"
        )

        try quote.focusFieldFromLeft(quote.principalField)
        quote.principalField.typeText("2500")
        _ = Polling().wait(timeout: 3) {
            quote.principalFieldValue() == "2500"
        }
        try requireCondition(
            quote.principalFieldValue() == "2500",
            in: app,
            "前置本金必須先是 2500 (實際：\(String(describing: quote.principalFieldValue())))"
        )
        try requireCondition(quote.isPrincipalFieldFocused(), in: app, "換欄前本金必須仍持有鍵盤焦點")

        // When
        try quote.focusFieldFromLeft(quote.localShippingField)
        quote.localShippingField.typeText("5")

        // Then
        _ = Polling().wait(timeout: 3) {
            quote.localShippingFieldValue() == "5" && quote.principalFieldValue() == "2500"
        }
        XCTAssertEqual(quote.localShippingFieldValue(), "5", "直接換欄後應以新運費取代原值")
        XCTAssertEqual(quote.principalFieldValue(), "2500", "換到當地運費時本金應保留原值")
    }

    // spectra-scenario: text-input-ergonomics / An untouched field returns to its display
    // spectra-scenario: text-input-ergonomics / An untouched field returns to its display / Untouched fields
    /// 驗證只聚焦已有本金會清空草稿並顯示零提示，沒有輸入就失焦仍還原原值
    ///
    /// - Throws: 必要的 UI 操作或前置條件失敗時丟出 UITestError.stopped
    func testFocusFieldFromLeft_本金未輸入即失焦_聚焦清空且恢復原值() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .empty))
        let quote = try QuoteScreen(app: app).open()
        try preparePrincipal(in: quote)
        try requireCondition(
            quote.principalField.placeholderValue == "0",
            in: app,
            "本金欄提示文字應維持為 0 (實際：\(String(describing: quote.principalField.placeholderValue)))"
        )

        // When
        try quote.focusFieldFromLeft(quote.principalField)
        let focusedValue = quote.principalFieldValue()
        try quote.dismissKeyboard(for: quote.principalField)
        _ = Polling().wait(timeout: 3) {
            quote.principalFieldValue() == "2500"
        }
        let finalValue = quote.principalFieldValue()

        // Then
        XCTAssertEqual(focusedValue, "0", "聚焦中應清空草稿，空欄的 value 會讀到提示文字 0")
        XCTAssertEqual(finalValue, "2500", "未輸入就失焦應還原原本本金")
    }

    // spectra-scenario: text-input-ergonomics / Typing updates dependent results before editing ends
    /// 驗證零值本金輸入時立即更新售價，不必等到收起鍵盤才試算
    ///
    /// - Throws: 必要的 UI 操作或前置條件失敗時丟出 UITestError.stopped
    func testFocusFieldFromLeft_零值本金輸入中_未失焦即更新建議售價() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .empty))
        let quote = try QuoteScreen(app: app).open()
        try requireCondition(
            quote.principalFieldValue() == "0",
            in: app,
            "初始本金應為零 (實際：\(String(describing: quote.principalFieldValue())))"
        )

        // When
        try quote.focusFieldFromLeft(quote.principalField)
        quote.principalField.typeText("1000")

        // Then
        _ = Polling().wait(timeout: 3) {
            quote.suggestedPriceValue() == "$30"
        }
        XCTAssertTrue(quote.isPrincipalFieldFocused(), "建議售價更新時本金應仍持有鍵盤焦點")
        XCTAssertEqual(quote.principalFieldValue(), "1000", "輸入中應顯示新本金")
        XCTAssertEqual(quote.suggestedPriceValue(), "$30", "鍵盤仍開啟時建議售價應已更新")
    }

    // spectra-scenario: text-input-ergonomics / Typing replaces a displayed zero
    // spectra-scenario: text-input-ergonomics / Typing replaces a displayed zero / Zero fields
    /// 驗證費用比例欄從零值開始輸入時不插入原文字，失焦後恢復兩位小數格式
    ///
    /// - Throws: 必要的 UI 操作或前置條件失敗時丟出 UITestError.stopped
    func testFocusFieldFromLeft_零值費用比例輸入_取代原值並恢復兩位小數() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let quote = try QuoteScreen(app: app).open()
        let feeName = LookupSeedFixture.platformFeeItem
        try quote.addFeeItem(named: feeName)
        let feeField = quote.feeValueField(named: feeName)
        let initialValue = quote.feeValueFieldValue(named: feeName)
        try requireCondition(
            initialValue == "0.00",
            in: app,
            "新加入的費用比例應先顯示 0.00 (實際：\(String(describing: initialValue)))"
        )

        // When
        try quote.focusFieldFromLeft(feeField)
        feeField.typeText("5")
        _ = Polling().wait(timeout: 3) {
            quote.feeValueFieldValue(named: feeName, timeout: 0) == "5"
        }
        let editingValue = quote.feeValueFieldValue(named: feeName, timeout: 0)
        try quote.dismissKeyboard(for: feeField)
        _ = Polling().wait(timeout: 3) {
            quote.feeValueFieldValue(named: feeName, timeout: 0) == "5.00"
        }
        let finalValue = quote.feeValueFieldValue(named: feeName, timeout: 0)

        // Then
        XCTAssertEqual(editingValue, "5", "費率輸入中應只顯示新輸入的文字")
        XCTAssertEqual(finalValue, "5.00", "失焦後費用比例應恢復兩位小數")
    }

    // spectra-scenario: text-input-ergonomics / Fraction digits follow the field's format
    // spectra-scenario: text-input-ergonomics / Fraction digits follow the field's format / Parsing outcomes stay the same
    /// 驗證報價本金可輸入小數，失焦後仍依原格式保留數值
    ///
    /// - Throws: 必要的 UI 操作或前置條件失敗時丟出 UITestError.stopped
    func testFocusFieldFromLeft_本金輸入小數_失焦後保留小數值() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .empty))
        let quote = try QuoteScreen(app: app).open()

        // When
        try quote.focusFieldFromLeft(quote.principalField)
        quote.principalField.typeText("22.8")
        try quote.dismissKeyboard(for: quote.principalField)

        // Then
        _ = Polling().wait(timeout: 3) {
            quote.principalFieldValue() == "22.8"
        }
        XCTAssertEqual(quote.principalFieldValue(), "22.8", "本金結束編輯後應保留輸入的小數")
    }
}

// MARK: - Private Method

private extension QuoteInputFocusUITests {

    /// 從左側聚焦輸入本金並收起鍵盤，確認既有本金為 2500
    ///
    /// - Parameters:
    ///   - quote: 已就緒的報價頁
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: UI 操作失敗或本金前置不符時丟出 UITestError.stopped
    func preparePrincipal(
        in quote: QuoteScreen,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try quote.focusFieldFromLeft(quote.principalField, file: file, line: line)
        quote.principalField.typeText("2500")
        try quote.dismissKeyboard(for: quote.principalField, file: file, line: line)
        _ = Polling().wait(timeout: 3) {
            quote.principalFieldValue() == "2500"
        }
        let value = quote.principalFieldValue()
        try requireCondition(
            value == "2500",
            in: quote.app,
            "建立既有本金的前置值必須是 2500，實際為 \(String(describing: value))",
            file: file,
            line: line
        )
    }
}
