//
//  OrderSummaryParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

@testable import BuyLedger

/// 訂單的財務摘要：收款、成本、費用、獲利與毛利率，含合併後的訂單與無卡折抵上限
struct OrderSummaryParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "order-summary"
}

// MARK: - Nested Types

extension OrderSummaryParity {

    /// 案例輸入
    struct Input: Codable {

        /// 要計算的訂單；有 `mergingOrder` 時是主訂單
        var order: ParityOrder

        /// 併入的副訂單；不合併時為缺值
        @ExplicitNull var mergingOrder: ParityOrder?

        /// 計算前要套用的付款方式旗標；不套用時為缺值
        @ExplicitNull var paymentMethodFlags: PaymentMethodFlags?
    }

    /// 案例結果
    struct Expected: Codable {

        /// 計算用的無卡折抵，已套用旗標
        var cardlessDeductionAmount: CanonicalDecimal

        /// 計算用的無卡補款，已套用旗標
        var cardlessSupplementAmount: CanonicalDecimal

        /// 成本明細，依畫面的排列順序
        var costLines: [CostLine]

        /// 費用合計
        var fees: CanonicalDecimal

        /// 毛利率
        var margin: CanonicalDecimal

        /// 獲利
        var profit: CanonicalDecimal

        /// 實際收款
        var revenue: CanonicalDecimal

        /// 三種運費的合計
        var shippingCost: CanonicalDecimal

        /// 總成本
        var totalCost: CanonicalDecimal
    }

    /// 成本明細的一列
    struct CostLine: Codable {

        /// 區塊的識別字串
        var id: String

        /// 區塊的金額
        var amount: CanonicalDecimal
    }
}

// MARK: - ParitySubjectProtocol

extension OrderSummaryParity: ParitySubjectProtocol {

    /// 金額邊界、費用組合與合併的案例
    var cases: [ParityCase<Input>] {
        amountCases + feeCases + mergeCases
    }

    /// 依序合併、套用旗標後計算財務摘要
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 財務摘要
    func evaluate(_ input: Input) -> Expected {
        var order = input.order.ledgerOrder
        if let mergingOrder = input.mergingOrder?.ledgerOrder {
            order = order.merged(with: mergingOrder, now: order.date) { _ in
                false
            }
        }
        if let flags = input.paymentMethodFlags {
            order = order.applyingPaymentMethodFlags(flags)
        }
        let summary = order.summary
        return Expected(
            cardlessDeductionAmount: CanonicalDecimal(order.cardlessDeductionAmount),
            cardlessSupplementAmount: CanonicalDecimal(order.cardlessSupplementAmount),
            costLines: summary.costLines.map {
                CostLine(id: $0.kind.identifier, amount: CanonicalDecimal($0.amount))
            },
            fees: CanonicalDecimal(summary.fees),
            margin: CanonicalDecimal(summary.margin),
            profit: CanonicalDecimal(summary.profit),
            revenue: CanonicalDecimal(summary.revenue),
            shippingCost: CanonicalDecimal(summary.shippingCost),
            totalCost: CanonicalDecimal(summary.totalCost)
        )
    }
}

// MARK: - Private Method

private extension OrderSummaryParity {

    /// 收款、毛利率與無卡折抵的邊界
    var amountCases: [ParityCase<Input>] {
        [
            single(
                "three shipping costs",
                ParityOrder(
                    id: "a",
                    itemCost: "812.5",
                    domesticShipping: 60,
                    internationalShipping: 150,
                    foreignDomesticShipping: "45.25",
                    chargedAmount: 1_290
                )
            ),
            single(
                "order in KRW",
                ParityOrder(
                    id: "a",
                    currency: "KRW",
                    itemCost: 684,
                    chargedAmount: 1_000
                )
            ),
            single(
                "order in JPY",
                ParityOrder(
                    id: "a",
                    currency: "JPY",
                    itemCost: "252.6316",
                    chargedAmount: 480
                )
            ),
            single("zero revenue", ParityOrder(id: "a", itemCost: 100)),
            single(
                "zero revenue after deduction",
                ParityOrder(
                    id: "a",
                    itemCost: 100,
                    chargedAmount: 500,
                    cardlessDeductionAmount: 500
                )
            ),
            single(
                "margin that does not terminate",
                ParityOrder(id: "a", itemCost: 1_153, chargedAmount: 1_290)
            ),
            single(
                "loss larger than revenue",
                ParityOrder(id: "a", itemCost: 1_000, chargedAmount: 300)
            ),
            single(
                "cardless deduction above the charged amount",
                ParityOrder(
                    id: "a",
                    itemCost: 200,
                    chargedAmount: 500,
                    cardlessDeductionAmount: 800,
                    cardlessSupplementAmount: 30
                ),
                flags: PaymentMethodFlags(isCardless: true, isBankTransfer: false)
            ),
            single(
                "cardless amounts ignored for other methods",
                ParityOrder(
                    id: "a",
                    itemCost: 200,
                    chargedAmount: 500,
                    cardlessDeductionAmount: 80,
                    cardlessSupplementAmount: 30
                ),
                flags: PaymentMethodFlags(isCardless: false, isBankTransfer: true)
            ),
            single(
                "four decimal places with twelve integer digits",
                ParityOrder(
                    id: "a",
                    itemCost: "0.0001",
                    chargedAmount: "999999999999.9999",
                    feeEntries: [ParityFeeEntry(name: "Fee", value: "0.0367")]
                )
            ),
        ]
    }

    /// 計算方式、比例基準與尾數處理的每一種組合，以及費用的排列順序
    var feeCases: [ParityCase<Input>] {
        let combinations = FeeCalculation.allCases.flatMap { calculation in
            FeeRateBase.allCases.flatMap { rateBase in
                FeeRounding.allCases.map { rounding in
                    ParityFeeEntry(
                        name: "Fee",
                        calculation: calculation,
                        rateBase: rateBase,
                        rounding: rounding,
                        value: calculation == .rate ? "0.05" : "45.5"
                    )
                }
            }
        }
        return combinations.map {
            single(
                "fee \($0.calculation.rawValue) \($0.rateBase.rawValue) \($0.rounding.rawValue)",
                ParityOrder(
                    id: "a",
                    itemCost: "1230.5",
                    foreignDomesticShipping: "99.5",
                    chargedAmount: 2_510,
                    feeEntries: [$0]
                )
            )
        } + [
            single(
                "fees listed by name with natural numbers",
                ParityOrder(
                    id: "a",
                    itemCost: 100,
                    chargedAmount: 1_000,
                    feeEntries: [
                        ParityFeeEntry(name: "Fee 10", calculation: .fixedAmount, value: 10),
                        ParityFeeEntry(name: "Fee 2", calculation: .fixedAmount, value: 2),
                    ]
                )
            ),
        ]
    }

    /// 合併後的訂單以每種尾數處理計算，以及固定金額與只有一邊有的費用
    var mergeCases: [ParityCase<Input>] {
        FeeRounding.allCases.map { rounding in
            merged(
                "merged rate \(rounding.rawValue)",
                primaryFees: [
                    ParityFeeEntry(name: "Fee", rounding: rounding, value: "0.05"),
                ],
                secondaryFees: [
                    ParityFeeEntry(name: "Fee", rounding: rounding, value: "0.03"),
                ]
            )
        } + [
            merged(
                "merged fixed fee and a fee on one side",
                primaryFees: [
                    ParityFeeEntry(name: "Shared fee", calculation: .fixedAmount, value: "30.5"),
                ],
                secondaryFees: [
                    ParityFeeEntry(name: "Shared fee", calculation: .fixedAmount, value: 45),
                    ParityFeeEntry(name: "Side fee", value: "0.02"),
                ]
            ),
            merged(
                "merged equal rates are kept without rounding",
                primaryFees: [ParityFeeEntry(name: "Fee", value: "0.03666")],
                secondaryFees: [ParityFeeEntry(name: "Fee", value: "0.03666")]
            ),
            ParityCase(
                name: "merged rate of the only order with a charged amount",
                input: Input(
                    order: ParityOrder(
                        id: "a",
                        chargedAmount: 0,
                        feeEntries: [ParityFeeEntry(name: "Fee", value: "0.02")]
                    ),
                    mergingOrder: ParityOrder(
                        id: "b",
                        chargedAmount: 1_000,
                        feeEntries: [ParityFeeEntry(name: "Fee", value: "0.03666")]
                    ),
                    paymentMethodFlags: nil
                )
            ),
        ]
    }

    /// 建立不合併的案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - order: 要計算的訂單
    ///   - flags: 計算前要套用的付款方式旗標
    /// - Returns: 案例
    func single(
        _ name: String,
        _ order: ParityOrder,
        flags: PaymentMethodFlags? = nil
    ) -> ParityCase<Input> {
        ParityCase(
            name: name,
            input: Input(order: order, mergingOrder: nil, paymentMethodFlags: flags)
        )
    }

    /// 建立收款 1,000 與 2,000 的兩筆訂單合併後計算的案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - primaryFees: 主訂單的費用
    ///   - secondaryFees: 副訂單的費用
    /// - Returns: 案例
    func merged(
        _ name: String,
        primaryFees: [ParityFeeEntry],
        secondaryFees: [ParityFeeEntry]
    ) -> ParityCase<Input> {
        ParityCase(
            name: name,
            input: Input(
                order: ParityOrder(
                    id: "a",
                    itemCost: 600,
                    chargedAmount: 1_000,
                    feeEntries: primaryFees
                ),
                mergingOrder: ParityOrder(
                    id: "b",
                    itemCost: 1_100,
                    chargedAmount: 2_000,
                    feeEntries: secondaryFees
                ),
                paymentMethodFlags: nil
            )
        )
    }
}
