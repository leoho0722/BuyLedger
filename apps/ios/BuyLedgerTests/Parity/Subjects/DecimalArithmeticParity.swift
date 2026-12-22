//
//  DecimalArithmeticParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation

@testable import BuyLedger

/// 公式用到的基本十進位運算：除法捨入、加減乘不丟位、百分比與金額取整
struct DecimalArithmeticParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "decimal-arithmetic"
}

// MARK: - Nested Types

extension DecimalArithmeticParity {

    /// 運算種類
    enum Operation: String, Codable {

        /// 相加
        case add

        /// 相除後捨入到小數十位
        case divideToTenPlaces

        /// 相乘
        case multiply

        /// 依尾數處理方式取整
        case roundAmount

        /// 百分比捨入到小數兩位
        case roundPercentage

        /// 相減
        case subtract
    }

    /// 案例輸入
    struct Input: Codable {

        /// 運算種類
        var operation: Operation

        /// 左側的數值；只有一個數值的運算只用它
        var lhs: CanonicalDecimal

        /// 右側的數值；只有一個數值的運算為缺值
        @ExplicitNull var rhs: CanonicalDecimal?

        /// 取整使用的尾數處理方式；其他運算為缺值
        @ExplicitNull var rounding: FeeRounding?
    }

    /// 案例結果
    struct Expected: Codable {

        /// 運算結果
        var result: CanonicalDecimal
    }
}

// MARK: - ParitySubjectProtocol

extension DecimalArithmeticParity: ParitySubjectProtocol {

    /// 除不盡、位數與中點、大數不丟位，以及正負金額取整的案例
    var cases: [ParityCase<Input>] {
        [
            binary(.divideToTenPlaces, 2, 3),
            binary(.divideToTenPlaces, -2, 3),
            binary(.divideToTenPlaces, 1, 6),
            binary(.divideToTenPlaces, -1, 6),
            binary(.divideToTenPlaces, 137, 1_290),
            binary(.divideToTenPlaces, -137, 1_290),
            binary(.divideToTenPlaces, 7, 3),
            binary(.divideToTenPlaces, 1, 30),
            binary(.divideToTenPlaces, 1, 20_000_000_000),
            binary(.divideToTenPlaces, -1, 20_000_000_000),
            binary(.divideToTenPlaces, 12_345_678_905, 100_000_000_000),
            binary(.divideToTenPlaces, 0, 1_290),
            binary(.divideToTenPlaces, 1_290, 1_290),
            binary(.add, 999_999_999_999, "0.0001"),
            binary(.add, "-0.1", "0.1"),
            binary(.subtract, 999_999_999_999, "0.0001"),
            binary(.subtract, "0.3", "0.1"),
            binary(.multiply, "999999999999.9999", "0.0367"),
            binary(.multiply, "0.0001", "0.0001"),
            binary(.multiply, "-1.1", "1.1"),
            percentage("3.665"),
            percentage("3.6649"),
            percentage("3.675"),
            percentage("4.995"),
            percentage("0.005"),
            percentage("0.0049"),
            percentage("100"),
        ]
            + roundings(of: "125.5")
            + roundings(of: "-125.5")
            + roundings(of: "126.5")
            + roundings(of: "125.0001")
            + roundings(of: "-125.0001")
            + roundings(of: "0.4999")
            + roundings(of: "999999999999.5")
            + roundings(of: "125")
    }

    /// 以公式實際使用的函式計算
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 運算結果
    /// - Throws: 案例缺少運算需要的欄位時拋出 `ParityFixtureError.invalidInput`
    func evaluate(_ input: Input) throws(ParityFixtureError) -> Expected {
        let lhs = input.lhs.value
        switch input.operation {
        case .add:
            let sum = try lhs + rightHandSide(of: input)
            return Expected(result: CanonicalDecimal(sum))

        case .divideToTenPlaces:
            let quotient = try lhs / rightHandSide(of: input)
            return Expected(result: CanonicalDecimal(quotient.roundedToTenDecimalPlaces()))

        case .multiply:
            let product = try lhs * rightHandSide(of: input)
            return Expected(result: CanonicalDecimal(product))

        case .roundAmount:
            guard let rounding = input.rounding else {
                throw .invalidInput(reason: "roundAmount 需要 rounding")
            }
            return Expected(result: CanonicalDecimal(rounding.rounded(lhs)))

        case .roundPercentage:
            let entry = ParityFeeEntry(name: "Fee", value: 0).orderFeeEntry
                .replacingValue(withPercentage: lhs)
            return Expected(result: CanonicalDecimal(entry.ratePercentage))

        case .subtract:
            let difference = try lhs - rightHandSide(of: input)
            return Expected(result: CanonicalDecimal(difference))
        }
    }
}

// MARK: - Private Method

private extension DecimalArithmeticParity {

    /// 建立兩個數值的運算案例
    ///
    /// - Parameters:
    ///   - operation: 運算種類
    ///   - lhs: 左側的數值
    ///   - rhs: 右側的數值
    /// - Returns: 以運算與數值命名的案例
    func binary(
        _ operation: Operation,
        _ lhs: CanonicalDecimal,
        _ rhs: CanonicalDecimal
    ) -> ParityCase<Input> {
        ParityCase(
            name: "\(operation.rawValue) \(lhs.text) and \(rhs.text)",
            input: Input(
                operation: operation,
                lhs: lhs,
                rhs: rhs,
                rounding: nil
            )
        )
    }

    /// 建立百分比捨入的案例
    ///
    /// - Parameter percentage: 百分比，3.67 代表 3.67%
    /// - Returns: 以百分比命名的案例
    func percentage(_ percentage: CanonicalDecimal) -> ParityCase<Input> {
        ParityCase(
            name: "roundPercentage \(percentage.text)",
            input: Input(
                operation: .roundPercentage,
                lhs: percentage,
                rhs: nil,
                rounding: nil
            )
        )
    }

    /// 建立同一個金額以每種尾數處理方式取整的案例
    ///
    /// - Parameter amount: 金額
    /// - Returns: 每種尾數處理方式各一個案例
    func roundings(of amount: CanonicalDecimal) -> [ParityCase<Input>] {
        FeeRounding.allCases.map {
            ParityCase(
                name: "roundAmount \(amount.text) \($0.rawValue)",
                input: Input(
                    operation: .roundAmount,
                    lhs: amount,
                    rhs: nil,
                    rounding: $0
                )
            )
        }
    }

    /// 取出運算需要的第二個數值
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 右側的數值
    /// - Throws: 案例沒有右側的數值時拋出 `ParityFixtureError.invalidInput`
    func rightHandSide(of input: Input) throws(ParityFixtureError) -> Decimal {
        guard let rhs = input.rhs else {
            throw .invalidInput(reason: "\(input.operation.rawValue) 需要 rhs")
        }
        return rhs.value
    }
}
