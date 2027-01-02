//
//  FeeEntryEditingParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

@testable import BuyLedger

/// 費用的編輯規則：兩筆費用合併、輸入百分比、夾在有效範圍與金額取整
struct FeeEntryEditingParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "fee-entry-editing"
}

// MARK: - Nested Types

extension FeeEntryEditingParity {

    /// 對費用執行的操作
    enum Action: String, Codable {

        /// 夾在有效範圍內
        case clampToValidRange

        /// 併入另一筆同名費用
        case combine

        /// 以輸入的百分比換掉比例費用的數值
        case replaceWithPercentage

        /// 依尾數處理方式取整
        case roundAmount
    }

    /// 案例輸入；每個操作只用到自己需要的欄位，其餘為缺值
    struct Input: Codable {

        /// 對費用執行的操作
        var action: Action

        /// 要取整的金額；只有取整使用
        @ExplicitNull var amount: CanonicalDecimal? = nil

        /// 計算兩筆費用金額的基準金額；只有合併使用
        @ExplicitNull var bases: Bases? = nil

        /// 要操作的費用；合併時是保留的那一筆，取整時為缺值
        @ExplicitNull var entry: ParityFeeEntry? = nil

        /// 被併入的費用；只有合併使用
        @ExplicitNull var mergedEntry: ParityFeeEntry? = nil

        /// 輸入的百分比，4.56 代表 4.56%；只有換掉數值使用
        @ExplicitNull var percentage: CanonicalDecimal? = nil

        /// 取整使用的尾數處理方式；只有取整使用
        @ExplicitNull var rounding: FeeRounding? = nil
    }

    /// 費用計算用的兩種基準金額
    struct Bases: Codable {

        /// 國外刷卡支付金額
        var foreignCardPayment: CanonicalDecimal

        /// 收款金額
        var chargedAmount: CanonicalDecimal
    }

    /// 案例結果
    struct Expected: Codable {

        /// 取整後的金額；其他操作為缺值
        @ExplicitNull var amount: CanonicalDecimal?

        /// 操作後的費用；取整時為缺值
        @ExplicitNull var entry: ParityFeeEntry?
    }
}

// MARK: - ParitySubjectProtocol

extension FeeEntryEditingParity: ParitySubjectProtocol {

    /// 合併的每種條件、小數第三位為 5 的百分比、夾限的邊界與正負金額的每種取整
    var cases: [ParityCase<Input>] {
        combineCases + replaceCases + clampCases + roundingCases
    }

    /// 對費用或金額執行操作
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 操作後的費用或取整後的金額
    /// - Throws: 案例缺少操作需要的欄位時拋出 `ParityFixtureError.invalidInput`
    func evaluate(_ input: Input) throws(ParityFixtureError) -> Expected {
        switch input.action {
        case .clampToValidRange:
            guard let entry = input.entry else {
                throw .invalidInput(reason: "clampToValidRange 需要 entry")
            }
            let clamped = entry.orderFeeEntry.clampedToValidRange()
            return Expected(amount: nil, entry: ParityFeeEntry(clamped))

        case .combine:
            guard let entry = input.entry,
                  let mergedEntry = input.mergedEntry,
                  let bases = input.bases else {
                throw .invalidInput(reason: "combine 需要 entry、mergedEntry 與 bases")
            }
            let combined = entry.orderFeeEntry.combined(
                with: mergedEntry.orderFeeEntry,
                on: FeeBaseAmounts(
                    foreignCardPayment: bases.foreignCardPayment.value,
                    chargedAmount: bases.chargedAmount.value
                )
            )
            return Expected(amount: nil, entry: ParityFeeEntry(combined))

        case .replaceWithPercentage:
            guard let entry = input.entry, let percentage = input.percentage else {
                throw .invalidInput(reason: "replaceWithPercentage 需要 entry 與 percentage")
            }
            let replaced = entry.orderFeeEntry.replacingValue(withPercentage: percentage.value)
            return Expected(amount: nil, entry: ParityFeeEntry(replaced))

        case .roundAmount:
            guard let amount = input.amount, let rounding = input.rounding else {
                throw .invalidInput(reason: "roundAmount 需要 amount 與 rounding")
            }
            return Expected(amount: CanonicalDecimal(rounding.rounded(amount.value)), entry: nil)
        }
    }
}

// MARK: - Private Method

private extension FeeEntryEditingParity {

    /// 兩筆費用合併：可以相加的條件與每一種改成固定金額的條件
    var combineCases: [ParityCase<Input>] {
        [
            combine(
                "combine rates with the same rule add",
                ParityFeeEntry(name: "Fee", value: "0.02", origin: .orderSource),
                ParityFeeEntry(name: "Fee", value: "0.03", origin: .paymentMethod)
            ),
            combine(
                "combine fixed amounts add",
                ParityFeeEntry(name: "Fee", calculation: .fixedAmount, value: "30.5"),
                ParityFeeEntry(name: "Fee", calculation: .fixedAmount, value: 45)
            ),
            combine(
                "combine fixed amounts with different bases still add",
                ParityFeeEntry(name: "Fee", calculation: .fixedAmount, value: 30),
                ParityFeeEntry(
                    name: "Fee",
                    calculation: .fixedAmount,
                    rateBase: .foreignCardPayment,
                    value: 45
                )
            ),
            combine(
                "combine rates above one are not clamped",
                ParityFeeEntry(name: "Fee", value: "0.7"),
                ParityFeeEntry(name: "Fee", value: "0.6")
            ),
            combine(
                "combine rates with different bases become a fixed amount",
                ParityFeeEntry(name: "Fee", value: "0.05"),
                ParityFeeEntry(name: "Fee", rateBase: .foreignCardPayment, value: "0.03")
            ),
            combine(
                "combine when the kept fee rounds becomes a fixed amount",
                ParityFeeEntry(name: "Fee", rounding: .roundUp, value: "0.0333"),
                ParityFeeEntry(name: "Fee", value: "0.02")
            ),
            combine(
                "combine when the merged fee rounds becomes a fixed amount",
                ParityFeeEntry(name: "Fee", value: "0.0333"),
                ParityFeeEntry(name: "Fee", rounding: .roundDown, value: "0.0222")
            ),
            combine(
                "combine when both fees round becomes a fixed amount",
                ParityFeeEntry(name: "Fee", rounding: .roundHalfUp, value: "0.0333"),
                ParityFeeEntry(name: "Fee", rounding: .roundHalfUp, value: "0.0222")
            ),
            combine(
                "combine fixed amounts when one rounds becomes a fixed amount",
                ParityFeeEntry(
                    name: "Fee",
                    calculation: .fixedAmount,
                    rounding: .roundUp,
                    value: "30.4"
                ),
                ParityFeeEntry(name: "Fee", calculation: .fixedAmount, value: 20)
            ),
            combine(
                "combine a fixed amount with a rate becomes a fixed amount",
                ParityFeeEntry(name: "Fee", calculation: .fixedAmount, value: 30),
                ParityFeeEntry(name: "Fee", value: "0.05")
            ),
            combine(
                "combine a rate with a fixed amount keeps the rate base",
                ParityFeeEntry(name: "Fee", rateBase: .foreignCardPayment, value: "0.05"),
                ParityFeeEntry(name: "Fee", calculation: .fixedAmount, value: 30)
            ),
        ]
    }

    /// 以百分比換掉數值：小數第三位為 5 的正負值、不是 5 的值與百分比的邊界
    var replaceCases: [ParityCase<Input>] {
        [
            replace("4.565"),
            replace("-4.565"),
            replace("4.564"),
            replace("4.56"),
            replace("3.666"),
            replace("0.005"),
            replace("-0.005"),
            replace("100.005"),
        ]
    }

    /// 夾在有效範圍：比例費用的上下界與界內，固定金額的下界與界內
    var clampCases: [ParityCase<Input>] {
        [
            clamp(.rate, "-0.1"),
            clamp(.rate, 0),
            clamp(.rate, "0.5"),
            clamp(.rate, 1),
            clamp(.rate, "1.2"),
            clamp(.fixedAmount, -5),
            clamp(.fixedAmount, 0),
            clamp(.fixedAmount, 5),
        ]
    }

    /// 正負金額與零套用每一種尾數處理方式
    var roundingCases: [ParityCase<Input>] {
        roundings(of: "-12.5")
            + roundings(of: "-12.4")
            + roundings(of: "-12.6")
            + roundings(of: "12.5")
            + roundings(of: "12.4")
            + roundings(of: 0)
    }

    /// 建立兩筆費用合併的案例，基準金額固定為國外刷卡支付 1,140 與收款 2,000
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - entry: 保留的費用
    ///   - mergedEntry: 被併入的費用
    /// - Returns: 案例
    func combine(
        _ name: String,
        _ entry: ParityFeeEntry,
        _ mergedEntry: ParityFeeEntry
    ) -> ParityCase<Input> {
        ParityCase(
            name: name,
            input: Input(
                action: .combine,
                bases: Bases(foreignCardPayment: 1_140, chargedAmount: 2_000),
                entry: entry,
                mergedEntry: mergedEntry
            )
        )
    }

    /// 建立以百分比換掉數值的案例，費用的其餘欄位都不是預設值
    ///
    /// - Parameter percentage: 輸入的百分比，4.56 代表 4.56%
    /// - Returns: 以百分比命名的案例
    func replace(_ percentage: CanonicalDecimal) -> ParityCase<Input> {
        ParityCase(
            name: "replace with percentage \(percentage.text)",
            input: Input(
                action: .replaceWithPercentage,
                entry: ParityFeeEntry(
                    name: "Fee",
                    rateBase: .foreignCardPayment,
                    rounding: .roundUp,
                    value: "0.05",
                    origin: .paymentMethod
                ),
                percentage: percentage
            )
        )
    }

    /// 建立夾在有效範圍的案例，費用的其餘欄位都不是預設值
    ///
    /// - Parameters:
    ///   - calculation: 費用的計算方式
    ///   - value: 費用的數值
    /// - Returns: 以計算方式與數值命名的案例
    func clamp(_ calculation: FeeCalculation, _ value: CanonicalDecimal) -> ParityCase<Input> {
        ParityCase(
            name: "clamp \(calculation.rawValue) \(value.text)",
            input: Input(
                action: .clampToValidRange,
                entry: ParityFeeEntry(
                    name: "Fee",
                    calculation: calculation,
                    rateBase: .foreignCardPayment,
                    rounding: .roundHalfUp,
                    value: value,
                    origin: .orderSource
                )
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
                input: Input(action: .roundAmount, amount: amount, rounding: $0)
            )
        }
    }
}
