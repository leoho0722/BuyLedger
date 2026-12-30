//
//  OrderReadComparisonTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// `OrderReadComparison` 的單元測試
struct OrderReadComparisonTests {

    /// 驗證讀取探針比較兩邊讀出的訂單與順序
    ///
    /// - Parameter comparison: 兩邊讀出的內容與預期的結果
    /// - Throws: SwiftData 讀取失敗時丟出錯誤
    @Test(arguments: [
        ReadComparison(
            testDescription: "內容與順序都相同",
            sharedOrders: .success(["A2", "A1"]),
            expected: .same
        ),
        ReadComparison(
            testDescription: "順序不同",
            sharedOrders: .success(["A1", "A2"]),
            expected: .different(
                ReturnedContentDifference(
                    legacyCode: "succeeded",
                    sharedCode: "succeeded",
                    fieldNames: ["id"]
                )
            )
        ),
        ReadComparison(
            testDescription: "共用資料庫讀不出來",
            sharedOrders: .failure(.failed(diagnosticCode: "SQLITE_CORRUPT")),
            expected: .different(
                ReturnedContentDifference(
                    legacyCode: "succeeded",
                    sharedCode: "SQLITE_CORRUPT",
                    fieldNames: []
                )
            )
        ),
        ReadComparison(
            testDescription: "讀取途中被取消",
            sharedOrders: .failure(.interrupted),
            expected: .unknown
        ),
    ])
    func readProbes_兩邊讀出的訂單_回報是否相同(comparison: ReadComparison) async throws {
        // Given
        let legacy = OrderReadComparison.Reads(fetchOrders: { Self.makeOrders(["A2", "A1"]) })
        let shared = OrderReadComparison.Reads(
            fetchOrders: { () throws(PersistenceError) in
                do throws(SharedLedgerError) {
                    return Self.makeOrders(try comparison.sharedOrders.get())
                } catch {
                    throw .fetchFailed(underlying: error)
                }
            }
        )
        let readComparison = OrderReadComparison(
            pair: LedgerReadPair(legacy: legacy, shared: shared)
        )
        let probe = try #require(readComparison.readProbes.first)

        // When
        let compareShared = try await probe.readLegacy()
        let outcome = await compareShared()

        // Then
        #expect(readComparison.readProbes.map(\.operationName) == ["fetchOrders"])
        #expect(outcome == comparison.expected)
    }
}

// MARK: - Nested Types

extension OrderReadComparisonTests {

    /// 一組兩邊讀出的內容
    struct ReadComparison: CustomTestStringConvertible, Sendable {

        /// 顯示在測試結果的說明
        let testDescription: String

        /// 共用資料庫讀出的訂單編號；SwiftData 固定讀出 `A2`、`A1`
        let sharedOrders: Result<[String], SharedLedgerError>

        /// 預期的比較結果
        let expected: LedgerReadOutcome
    }
}

// MARK: - Private Method

private extension OrderReadComparisonTests {

    /// 建立只有編號不同的訂單
    ///
    /// - Parameter ids: 訂單編號
    /// - Returns: 依傳入順序排列的訂單
    static func makeOrders(_ ids: [String]) -> [LedgerOrder] {
        ids.map { OrderTestSupport.makeOrder(id: $0) }
    }
}
