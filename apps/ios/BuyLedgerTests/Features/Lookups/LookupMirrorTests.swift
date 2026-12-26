//
//  LookupMirrorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// `LookupMirror` 的單元測試
struct LookupMirrorTests {

    /// 驗證讀取探針比較兩邊讀出的目錄、讀取失敗的種類與訂單數
    ///
    /// - Parameter comparison: 共用資料庫讀出的內容與預期的結果
    /// - Throws: 建立或刪除暫存目錄失敗、或讀取失敗時丟出錯誤
    @Test(arguments: [
        ReadComparison(
            testDescription: "內容與順序都相同",
            paymentMethods: ["轉帳", "現金"],
            failedKinds: [],
            orderCounts: ["轉帳": 1, "現金": 2],
            expectedFieldNames: [[], []]
        ),
        ReadComparison(
            testDescription: "付款方式的順序不同",
            paymentMethods: ["現金", "轉帳"],
            failedKinds: [],
            orderCounts: ["轉帳": 1, "現金": 2],
            expectedFieldNames: [["paymentMethods"], ["count"]]
        ),
        ReadComparison(
            testDescription: "有一種主檔讀取失敗",
            paymentMethods: ["轉帳", "現金"],
            failedKinds: [.feeItem],
            orderCounts: ["轉帳": 1, "現金": 2],
            expectedFieldNames: [["failedKinds"], []]
        ),
        ReadComparison(
            testDescription: "訂單數不同",
            paymentMethods: ["轉帳", "現金"],
            failedKinds: [],
            orderCounts: ["轉帳": 1, "現金": 3],
            expectedFieldNames: [[], ["count"]]
        ),
    ])
    func readProbes_兩邊讀出的內容_回報是否相同(comparison: ReadComparison) async throws {
        try await SharedLedgerTestSupport.withMirroring { mirroring, _ in
            // Given
            let mirror = LookupMirror(
                pair: MirroredPair(
                    legacy: makeReadingService(
                        paymentMethods: ["轉帳", "現金"],
                        failedKinds: [],
                        orderCounts: ["轉帳": 1, "現金": 2]
                    ),
                    shared: makeReadingService(
                        paymentMethods: comparison.paymentMethods,
                        failedKinds: comparison.failedKinds,
                        orderCounts: comparison.orderCounts
                    ),
                    mirroring: mirroring
                )
            )

            // When
            var outcomes: [MirroredWriteOutcome] = []
            for probe in mirror.readProbes {
                let compareSecondary = try await probe.readPrimary()
                outcomes.append(await compareSecondary())
            }

            // Then
            #expect(mirror.readProbes.map(\.operationName) == ["fetchCatalog", "countOrders"])
            #expect(outcomes == comparison.expectedOutcomes)
        }
    }
}

// MARK: - Nested Types

extension LookupMirrorTests {

    /// 一組共用資料庫讀出的內容；SwiftData 固定讀出「轉帳」1 筆與「現金」2 筆
    struct ReadComparison: CustomTestStringConvertible, Sendable {

        /// 顯示在測試結果的說明
        let testDescription: String

        /// 依順序的付款方式
        let paymentMethods: [String]

        /// 讀取失敗的種類
        let failedKinds: Set<LookupCatalogKind>

        /// 各付款方式的訂單數
        let orderCounts: [String: Int]

        /// 每個探針預期不同的欄位，沒有不同時是空的
        let expectedFieldNames: [[String]]
    }
}

private extension LookupMirrorTests.ReadComparison {

    /// 每個探針預期的比較結果
    var expectedOutcomes: [MirroredWriteOutcome] {
        expectedFieldNames.map { fieldNames in
            guard !fieldNames.isEmpty else {
                return .same
            }
            return .different(
                ReturnedContentDifference(
                    legacyCode: "succeeded",
                    sharedCode: "succeeded",
                    fieldNames: fieldNames
                )
            )
        }
    }
}

// MARK: - Private Method

private extension LookupMirrorTests {

    /// 建立讀出固定內容的主檔 Service
    ///
    /// - Parameters:
    ///   - paymentMethods: 依順序的付款方式
    ///   - failedKinds: 讀取失敗的種類
    ///   - orderCounts: 各付款方式的訂單數
    /// - Returns: 主檔 Service
    func makeReadingService(
        paymentMethods: [String],
        failedKinds: Set<LookupCatalogKind>,
        orderCounts: [String: Int]
    ) -> LookupService {
        var service = LookupService.testValue
        service.fetchCatalog = {
            LookupCatalogReadResult(
                catalog: LookupCatalog(
                    paymentMethods: paymentMethods.map { .withoutFlags(name: $0) }
                ),
                failedKinds: failedKinds
            )
        }
        service.countOrders = { orderCounts[$0] ?? 0 }
        return service
    }
}
