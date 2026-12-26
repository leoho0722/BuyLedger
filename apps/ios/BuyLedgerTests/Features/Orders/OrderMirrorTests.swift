//
//  OrderMirrorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// `OrderMirror` 的單元測試
struct OrderMirrorTests {

    /// 驗證讀取探針比較兩邊讀出的訂單與順序
    ///
    /// - Parameter comparison: 兩邊讀出的內容與預期的結果
    /// - Throws: 建立或刪除暫存目錄失敗、或讀取失敗時丟出錯誤
    @Test(arguments: [
        ReadComparison(
            testDescription: "內容與順序都相同",
            secondaryOrders: .success(["A2", "A1"]),
            expected: .same
        ),
        ReadComparison(
            testDescription: "順序不同",
            secondaryOrders: .success(["A1", "A2"]),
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
            secondaryOrders: .failure(.failed(diagnosticCode: "SQLITE_CORRUPT")),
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
            secondaryOrders: .failure(.interrupted),
            expected: .unknown
        ),
    ])
    func readProbes_兩邊讀出的訂單_回報是否相同(comparison: ReadComparison) async throws {
        try await SharedLedgerTestSupport.withMirroring { mirroring, _ in
            // Given
            let primary = OrderMirror.Reads(fetchOrders: { Self.makeOrders(["A2", "A1"]) })
            let secondary = OrderMirror.Reads(
                fetchOrders: { () throws(PersistenceError) in
                    do throws(SharedLedgerError) {
                        return Self.makeOrders(try comparison.secondaryOrders.get())
                    } catch {
                        throw .fetchFailed(underlying: error)
                    }
                }
            )
            let mirror = OrderMirror(
                pair: MirroredPair(legacy: primary, shared: secondary, mirroring: mirroring)
            )
            let probe = try #require(mirror.readProbes.first)

            // When
            let compareSecondary = try await probe.readPrimary()
            let outcome = await compareSecondary()

            // Then
            #expect(mirror.readProbes.map(\.operationName) == ["fetchOrders"])
            #expect(outcome == comparison.expected)
        }
    }
}

// MARK: - Nested Types

extension OrderMirrorTests {

    /// 一組兩邊讀出的內容
    struct ReadComparison: CustomTestStringConvertible, Sendable {

        /// 顯示在測試結果的說明
        let testDescription: String

        /// 共用資料庫讀出的訂單編號；SwiftData 固定讀出 `A2`、`A1`
        let secondaryOrders: Result<[String], SharedLedgerError>

        /// 預期的比較結果
        let expected: MirroredWriteOutcome
    }
}

// MARK: - Private Method

private extension OrderMirrorTests {

    /// 建立只有編號不同的訂單
    ///
    /// - Parameter ids: 訂單編號
    /// - Returns: 依傳入順序排列的訂單
    static func makeOrders(_ ids: [String]) -> [LedgerOrder] {
        ids.map { OrderServiceTestSupport.makeOrder(id: $0) }
    }
}
