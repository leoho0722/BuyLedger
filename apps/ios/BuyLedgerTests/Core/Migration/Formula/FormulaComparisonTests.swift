//
//  FormulaComparisonTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedMigration
import Foundation
import Testing

@testable import BuyLedger

/// `FormulaComparison` 與 `FormulaMismatch` 的單元測試，共用模組端是真的公式
struct FormulaComparisonTests {

    // spectra-scenario: migration-diagnostics / Reconciling equal results
    /// 驗證多幣別、合併、各種費用、折抵補款、沒有收款與毛利率剛好在中點的訂單，兩邊每一項都相同
    ///
    /// - Throws: 建立共用物件失敗時丟出錯誤
    @Test
    func mismatches_各種訂單_兩邊每一項相同() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let comparison = FormulaComparison(
                reconciliation: KotlinReference(environment.object.formulaReconciliation())
            )
            let orders = makeVariedOrders()

            // When
            let mismatches = comparison.mismatches(in: orders)

            // Then
            #expect(mismatches == [])
        }
    }

    /// 驗證一筆訂單的每一項結果都等於手算的數值，兩邊不是一起算錯
    ///
    /// - Throws: 轉換訂單或建立共用物件失敗時丟出錯誤
    @Test
    func mismatches_手算的訂單_兩邊都等於手算的數值() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let reconciliation = KotlinReference(environment.object.formulaReconciliation())
            // 收款 1770 + 補款 30 - 折抵 100 = 1700
            // 費用 (1000 + 50) * 0.015 = 15.75，1770 * 0.05 = 88.5 進位成 89，固定 20
            // 成本 1000 + (60 + 100 + 50) + 124.75 = 1334.75，獲利 365.25
            let order = makeLegacyOrder(
                .fixture(
                    id: "A0001",
                    itemCost: 1_000,
                    domesticShipping: 60,
                    internationalShipping: 100,
                    foreignDomesticShipping: 50,
                    chargedAmount: 1_770,
                    cardlessDeductionAmount: 100,
                    cardlessSupplementAmount: 30,
                    feeEntries: [
                        .fixture(rateBase: .foreignCardPayment, value: .literal("0.015")),
                        .fixture(rounding: .roundUp, value: .literal("0.05")),
                        .fixture(calculation: .fixedAmount, value: 20),
                    ]
                )
            )
            let rawOrder = try LegacyRecordConverter().convert(order, itemID: \.id)

            // When
            let evaluation = reconciliation.object.evaluateOrder(order: rawOrder)
            let mismatches = FormulaComparison(reconciliation: reconciliation)
                .mismatches(in: [order])

            // Then
            guard case .evaluated(let result) = evaluation.sealedType() else {
                Issue.record("共用模組沒有算出結果")
                return
            }
            let sharedResults = result.value.values.map { "\($0.name)=\($0.value)" }
            #expect(
                sharedResults == [
                    "revenue=1700",
                    "itemCost=1000",
                    "domesticShipping=60",
                    "internationalShipping=100",
                    "foreignDomesticShipping=50",
                    "shippingCost=210",
                    "fees=124.75",
                    "totalCost=1334.75",
                    "profit=365.25",
                    "margin=0.2148529412",
                    "feeLines#1=15.75",
                    "feeLines#2=89",
                    "feeLines#3=20",
                ]
            )
            #expect(mismatches == [])
        }
    }

    // spectra-scenario: migration-diagnostics / A formula result differs
    /// 驗證兩邊的獲利捨入不同時，只指出那一筆訂單的獲利，問題紀錄沒有金額
    ///
    /// - Throws: 建立共用物件失敗時丟出錯誤
    /// - Note: 獲利的精確值有 42 位有效數字，`Decimal` 最多保留 38 位左右，共用模組保留全部
    @Test
    func mismatches_獲利的捨入不同_只指出訂單編號與獲利() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let comparison = FormulaComparison(
                reconciliation: KotlinReference(environment.object.formulaReconciliation())
            )
            let orders = [
                makeLegacyOrder(.fixture(id: "A0001", itemCost: 600, chargedAmount: 1_000)),
                makeLegacyOrder(
                    .fixture(
                        id: "A0002",
                        itemCost: .literal("0.1234567890123456789012"),
                        chargedAmount: .literal("12345678901234567890")
                    )
                ),
            ]

            // When
            let findings = comparison.mismatches(in: orders).map(\.finding)

            // Then
            #expect(findings.map(\.code) == ["formulaMismatch"])
            #expect(findings.map(\.entity) == ["order"])
            #expect(findings.map(\.reference) == ["A0002"])
            #expect(findings.map(\.detail) == ["profit"])
        }
    }

    /// 驗證一筆訂單無法計算時指出原因，不含金額與費用名稱，其餘訂單照樣比較
    ///
    /// - Throws: 建立共用物件失敗時丟出錯誤
    @Test
    func mismatches_有無法計算的訂單_指出各自的原因() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let comparison = FormulaComparison(
                reconciliation: KotlinReference(environment.object.formulaReconciliation())
            )
            let oversizedItem = LedgerOrderItem(
                id: UUID(1),
                name: "商品",
                quantity: 2_147_483_648,
                unitPrice: 1
            )
            var uncomputableOrder = makeLegacyOrder(.fixture(id: "A0001"))
            uncomputableOrder.chargedAmount = .nan
            var unreadableOrder = makeLegacyOrder(.fixture(id: "A0003"))
            unreadableOrder.feeEntries = [
                PersistedFeeEntry(
                    name: "刷卡手續費",
                    calculation: "rate",
                    rateBase: "chargedAmount",
                    rounding: "sideways",
                    value: 1,
                    origin: "other"
                ),
            ]
            let orders = [
                uncomputableOrder,
                makeLegacyOrder(.fixture(id: "A0002", items: [oversizedItem])),
                unreadableOrder,
                makeLegacyOrder(.fixture(id: "A0004", itemCost: 600, chargedAmount: 1_000)),
            ]

            // When
            let findings = comparison.mismatches(in: orders).map(\.finding)

            // Then
            #expect(findings.map(\.reference) == ["A0001", "A0002", "A0003"])
            #expect(
                findings.map(\.detail) == [
                    "sharedFailed.dataCorruption",
                    "unconvertible.unstorableValue",
                    "unconvertible.unreadableValue.feeEntries.rounding",
                ]
            )
        }
    }

    /// 驗證沒有訂單時回傳空的結果
    ///
    /// - Throws: 建立共用物件失敗時丟出錯誤
    @Test
    func mismatches_沒有訂單_回傳空的結果() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let comparison = FormulaComparison(
                reconciliation: KotlinReference(environment.object.formulaReconciliation())
            )

            // When
            let mismatches = comparison.mismatches(in: [])

            // Then
            #expect(mismatches == [])
        }
    }

    /// 驗證比較兩組結果時，數值不同與只有一邊有的項目都列出，相同的項目不列
    @Test
    func formulaMismatch_數值不同與缺少項目_逐項列出名稱() {
        // Given
        let appItems = [
            FormulaComparison.ResultItem(name: "revenue", amount: 1_000),
            FormulaComparison.ResultItem(name: "profit", amount: 400),
            FormulaComparison.ResultItem(name: "feeLines#1", amount: 35),
        ]
        let sharedItems = [
            FormulaComparison.ResultItem(name: "revenue", amount: 1_000),
            FormulaComparison.ResultItem(name: "profit", amount: 401),
            FormulaComparison.ResultItem(name: "margin", amount: .literal("0.4")),
        ]

        // When
        let mismatch = FormulaMismatch(
            orderID: "A0001",
            appItems: appItems,
            sharedItems: sharedItems
        )

        // Then
        #expect(
            mismatch?.finding.detail == "profit, feeLines#1.missingInShared, margin.missingInApp"
        )
    }

    /// 驗證兩組結果相同時沒有不同的項目，順序不同不算不同
    @Test
    func formulaMismatch_結果相同但順序不同_沒有不同() {
        // Given
        let revenue = FormulaComparison.ResultItem(name: "revenue", amount: 1_000)
        let profit = FormulaComparison.ResultItem(name: "profit", amount: .literal("400.50"))

        // When
        let mismatch = FormulaMismatch(
            orderID: "A0001",
            appItems: [revenue, profit],
            sharedItems: [profit, revenue]
        )

        // Then
        #expect(mismatch == nil)
    }
}

// MARK: - Private Method

private extension FormulaComparisonTests {

    /// 把訂單轉成快照的內容
    ///
    /// - Parameter order: 訂單
    /// - Returns: 快照的訂單，不含照片
    func makeLegacyOrder(_ order: LedgerOrder) -> LegacyOrder {
        LegacyOrder(OrderRecord(order: order))
    }

    /// 建立涵蓋各種財務欄位的訂單，編號是要涵蓋的情況
    ///
    /// - Returns: 快照的訂單
    func makeVariedOrders() -> [LegacyOrder] {
        let orders: [LedgerOrder] = [
            .fixture(
                id: "多種費用",
                status: .delivered,
                currency: .jpy,
                itemCost: .literal("1234.56"),
                domesticShipping: 60,
                internationalShipping: .literal("180.5"),
                foreignDomesticShipping: .literal("43.21"),
                chargedAmount: 3_199,
                feeEntries: [
                    .fixture(rateBase: .foreignCardPayment, value: .literal("0.015")),
                    .fixture(rounding: .roundHalfUp, value: .literal("0.055")),
                    .fixture(rounding: .roundUp, value: .literal("0.0333")),
                    .fixture(rounding: .roundDown, value: .literal("0.0299")),
                    .fixture(calculation: .fixedAmount, value: .literal("35.5")),
                    .fixture(
                        calculation: .fixedAmount,
                        rounding: .roundHalfUp,
                        value: .literal("12.5")
                    ),
                ]
            ),
            .fixture(
                id: "折抵與補款",
                currency: .krw,
                itemCost: 700,
                chargedAmount: 1_000,
                cardlessDeductionAmount: 150,
                cardlessSupplementAmount: 50,
                feeEntries: [.fixture(value: .literal("0.03"))]
            ),
            .fixture(id: "沒有收款", itemCost: 500, domesticShipping: 60),
            .fixture(id: "折抵超過收款", chargedAmount: 100, cardlessDeductionAmount: 300),
            .fixture(id: "除不盡", itemCost: 200, chargedAmount: 300),
            // 1 / 2048 = 0.00048828125，第 11 位小數剛好是 5
            .fixture(id: "毛利率在中點", itemCost: 2_047, chargedAmount: 2_048),
            .fixture(id: "負毛利率在中點", itemCost: 2_049, chargedAmount: 2_048),
            .fixture(
                id: "合併來源",
                status: .merged,
                currency: .usd,
                chargedAmount: 700
            ),
            .fixture(
                id: "合併結果",
                currency: .usd,
                itemCost: 900,
                chargedAmount: 1_700,
                mergedSourceIDs: ["合併來源"]
            ),
        ]
        return orders.map { makeLegacyOrder($0) }
    }
}
