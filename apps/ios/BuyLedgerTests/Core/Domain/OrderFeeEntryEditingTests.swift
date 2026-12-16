//
//  OrderFeeEntryEditingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/15.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderFeeEntry` 編輯用成員的單元測試，涵蓋改數值、比例的百分比讀寫與數值有效範圍夾限
struct OrderFeeEntryEditingTests {

    // MARK: - Properties

    /// 百分比範例表的五列：輸入的百分比與預期儲存的比例
    private static let writeCases: [WriteCase] = [
        WriteCase(percentage: "4.56", expectedRate: "0.0456"),
        WriteCase(percentage: "1.5", expectedRate: "0.015"),
        WriteCase(percentage: "2.8", expectedRate: "0.028"),
        WriteCase(percentage: "4.567", expectedRate: "0.0457"),
        WriteCase(percentage: "4.565", expectedRate: "0.0457"),
    ]

    /// 讀出百分比的四列：儲存的比例與預期顯示的百分比
    private static let displayCases: [DisplayCase] = [
        DisplayCase(rate: "0.0456", expectedPercentage: "4.56"),
        DisplayCase(rate: "0.015", expectedPercentage: "1.5"),
        DisplayCase(rate: "0.028", expectedPercentage: "2.8"),
        DisplayCase(rate: "0.0457", expectedPercentage: "4.57"),
    ]

    /// 數值欄讀值的三列：比例費用讀出百分比，固定金額讀出原金額
    private static let inputValueCases: [InputValueCase] = [
        InputValueCase(calculation: .rate, value: "0.0456", expectedInputValue: "4.56"),
        InputValueCase(calculation: .fixedAmount, value: "60", expectedInputValue: "60"),
        InputValueCase(calculation: .fixedAmount, value: "30.5", expectedInputValue: "30.5"),
    ]

    /// 數值欄寫入的五列：比例費用輸入百分比並捨入到兩位小數且不夾限，固定金額原樣寫入
    private static let replacingInputCases: [ReplacingInputCase] = [
        ReplacingInputCase(calculation: .rate, input: "4.56", expectedValue: "0.0456"),
        ReplacingInputCase(calculation: .rate, input: "4.565", expectedValue: "0.0457"),
        ReplacingInputCase(calculation: .rate, input: "150", expectedValue: "1.5"),
        ReplacingInputCase(calculation: .fixedAmount, input: "60", expectedValue: "60"),
        ReplacingInputCase(calculation: .fixedAmount, input: "4.567", expectedValue: "4.567"),
    ]

    /// 數值有效範圍夾限的八列：比例費用夾在 0 至 1，固定金額不小於 0 且沒有上限
    private static let clampCases: [ClampCase] = [
        ClampCase(calculation: .rate, value: "-0.1", expectedValue: "0"),
        ClampCase(calculation: .rate, value: "1.5", expectedValue: "1"),
        ClampCase(calculation: .rate, value: "0.05", expectedValue: "0.05"),
        ClampCase(calculation: .rate, value: "0", expectedValue: "0"),
        ClampCase(calculation: .rate, value: "1", expectedValue: "1"),
        ClampCase(calculation: .fixedAmount, value: "30", expectedValue: "30"),
        ClampCase(calculation: .fixedAmount, value: "150", expectedValue: "150"),
        ClampCase(calculation: .fixedAmount, value: "-30", expectedValue: "0"),
    ]

    /// 驗證換掉數值後只有數值不同，名稱、算法、基準、尾數處理與來源都沿用原費用
    @Test
    func replacingValue_換成新數值_其他設定不變() {
        // Given
        let entry = OrderFeeEntry(
            name: "平台手續費",
            calculation: .rate,
            rateBase: .foreignCardPayment,
            rounding: .roundUp,
            value: Decimal.literal("0.05"),
            origin: .orderSource
        )

        // When
        let replaced = entry.replacingValue(with: Decimal.literal("0.08"))

        // Then
        #expect(replaced.name == entry.name)
        #expect(replaced.calculation == entry.calculation)
        #expect(replaced.rateBase == entry.rateBase)
        #expect(replaced.rounding == entry.rounding)
        #expect(replaced.origin == entry.origin)
        #expect(replaced.value == Decimal.literal("0.08"))
    }

    // spectra-scenario: order-editor-options / A two-decimal percentage is stored exactly / percentage entry
    /// 驗證輸入的百分比換成比例時，兩位小數內的百分比除以 100 後原值儲存，多於兩位小數先捨入到兩位小數
    ///
    /// - Parameter testCase: 範例表的一列，含輸入的百分比與預期儲存的比例
    @Test(arguments: OrderFeeEntryEditingTests.writeCases)
    func replacingValue_輸入百分比_儲存比例與範例表相同(testCase: WriteCase) {
        // Given
        let entry = OrderFeeEntry.fixture(
            name: "刷卡手續費",
            calculation: .rate,
            rateBase: .foreignCardPayment,
            value: Decimal.literal("0.05")
        )

        // When
        let replaced = entry.replacingValue(withPercentage: Decimal.literal(testCase.percentage))

        // Then
        #expect(replaced.value == Decimal.literal(testCase.expectedRate))
    }

    /// 驗證負的百分比在中點同樣向遠離零的方向捨入，-4.565 捨入為 -4.57，儲存比例為 -0.0457
    @Test
    func replacingValue_負百分比的中點_向遠離零的方向捨入() {
        // Given
        let entry = OrderFeeEntry.fixture(
            name: "刷卡手續費",
            calculation: .rate,
            rateBase: .foreignCardPayment,
            value: Decimal.literal("0.05")
        )

        // When
        let replaced = entry.replacingValue(withPercentage: Decimal.literal("-4.565"))

        // Then
        #expect(replaced.value == Decimal.literal("-0.0457"))
    }

    // spectra-scenario: order-editor-options / Viewing a rate field without editing it leaves the draft unchanged
    /// 驗證把讀出的百分比原樣寫回，費用與原本完全相同，只看不改欄位時草稿不變
    @Test
    func replacingValue_寫回讀出的百分比_費用不變() {
        // Given
        let entry = OrderFeeEntry.fixture(
            name: "刷卡手續費",
            calculation: .rate,
            rateBase: .foreignCardPayment,
            value: Decimal.literal("0.0456")
        )

        // When
        let replaced = entry.replacingValue(withPercentage: entry.ratePercentage)

        // Then
        #expect(replaced == entry)
    }

    /// 驗證比例費用讀出的百分比為數值乘以 100，儲存比例 0.0456 顯示為 4.56
    ///
    /// - Parameter testCase: 儲存的比例與預期顯示的百分比
    @Test(arguments: OrderFeeEntryEditingTests.displayCases)
    func ratePercentage_比例費用_數值乘以一百(testCase: DisplayCase) {
        // Given
        let entry = OrderFeeEntry.fixture(
            name: "刷卡手續費",
            calculation: .rate,
            rateBase: .foreignCardPayment,
            value: Decimal.literal(testCase.rate)
        )

        // When
        let percentage = entry.ratePercentage

        // Then
        #expect(percentage == Decimal.literal(testCase.expectedPercentage))
    }

    /// 驗證數值欄讀到的數值，比例費用是數值乘以 100 的百分比，固定金額是原本的新台幣金額
    ///
    /// - Parameter testCase: 算法、儲存的數值與預期數值欄讀到的數值
    @Test(arguments: OrderFeeEntryEditingTests.inputValueCases)
    func inputValue_比例與固定金額_百分比與金額(testCase: InputValueCase) {
        // Given
        let entry = OrderFeeEntry.fixture(
            calculation: testCase.calculation,
            value: Decimal.literal(testCase.value)
        )

        // When
        let inputValue = entry.inputValue

        // Then
        #expect(inputValue == Decimal.literal(testCase.expectedInputValue))
    }

    /// 驗證以數值欄輸入的值換掉數值：比例費用當百分比捨入到兩位小數後存成比例且不夾限，固定金額原樣存入，其餘設定與來源不變
    ///
    /// - Parameter testCase: 算法、輸入的值與預期儲存的數值
    @Test(arguments: OrderFeeEntryEditingTests.replacingInputCases)
    func replacingInputValue_比例與固定金額_依算法換掉數值且其他設定不變(testCase: ReplacingInputCase) {
        // Given
        let entry = OrderFeeEntry.fixture(
            name: "平台手續費",
            calculation: testCase.calculation,
            rateBase: .foreignCardPayment,
            rounding: .roundUp,
            value: Decimal.literal("0.05"),
            origin: .orderSource
        )

        // When
        let replaced = entry.replacingInputValue(Decimal.literal(testCase.input))

        // Then
        #expect(
            replaced == OrderFeeEntry.fixture(
                name: "平台手續費",
                calculation: testCase.calculation,
                rateBase: .foreignCardPayment,
                rounding: .roundUp,
                value: Decimal.literal(testCase.expectedValue),
                origin: .orderSource
            )
        )
    }

    /// 驗證比例費用的數值限制在 0 至 1，範圍內不變；固定金額負數變成 0，0 以上沒有上限而原樣回傳
    ///
    /// - Parameter testCase: 夾限範例的一列，含算法、輸入數值與預期數值
    @Test(arguments: OrderFeeEntryEditingTests.clampCases)
    func clampedToValidRange_各種數值_比例限制在零到一且固定金額不小於零(testCase: ClampCase) {
        // Given
        let entry = OrderFeeEntry.fixture(
            name: "刷卡手續費",
            calculation: testCase.calculation,
            rateBase: .foreignCardPayment,
            value: Decimal.literal(testCase.value)
        )

        // When
        let clamped = entry.clampedToValidRange()

        // Then
        #expect(clamped.value == Decimal.literal(testCase.expectedValue))
        #expect(clamped.calculation == entry.calculation)
        #expect(clamped.name == entry.name)
        #expect(clamped.origin == entry.origin)
    }
}

// MARK: - Nested Types

extension OrderFeeEntryEditingTests {

    /// 百分比範例表的一列，輸入與預期儲存的比例都以字串記載
    struct WriteCase: Sendable {

        /// 使用者輸入的百分比字串
        let percentage: String

        /// 預期儲存的比例字串
        let expectedRate: String
    }

    /// 讀出百分比的一列，儲存的比例與預期顯示的百分比都以字串記載
    struct DisplayCase: Sendable {

        /// 儲存的比例字串
        let rate: String

        /// 預期顯示的百分比字串
        let expectedPercentage: String
    }

    /// 數值欄讀值的一列，儲存的數值與預期讀到的數值都以字串記載
    struct InputValueCase: Sendable {

        /// 計算方式
        let calculation: FeeCalculation

        /// 儲存的數值字串
        let value: String

        /// 預期數值欄讀到的數值字串
        let expectedInputValue: String
    }

    /// 數值欄寫入的一列，輸入的值與預期儲存的數值都以字串記載
    struct ReplacingInputCase: Sendable {

        /// 計算方式
        let calculation: FeeCalculation

        /// 數值欄輸入的值字串，比例費用為百分比，固定金額為新台幣金額
        let input: String

        /// 預期儲存的數值字串
        let expectedValue: String
    }

    /// 數值有效範圍夾限的一列，輸入與預期的數值都以字串記載
    struct ClampCase: Sendable {

        /// 計算方式
        let calculation: FeeCalculation

        /// 輸入的數值字串
        let value: String

        /// 預期夾限後的數值字串
        let expectedValue: String
    }
}
