//
//  SharedRowCacheTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `SharedRowCache` 的測試，以 Swift 物件代替共用模組的列
@MainActor
struct SharedRowCacheTests {

    /// 驗證同一個列物件只對映一次，再次取得的是第一次的結果
    @Test("同一個列只對映一次")
    func value_同一個列物件_只對映一次() {
        // Given
        let cache = SharedRowCache<Row, Int>()
        let row = Row()
        var mappingCount = 0
        cache.prepare(for: 1)

        // When
        let values = (0..<3).map { _ in
            cache.value(for: row) { _ in
                mappingCount += 1
                return mappingCount
            }
        }

        // Then
        #expect(values == [1, 1, 1])
    }

    /// 驗證內容相同但不是同一個物件的列各自對映
    @Test("不同的列各自對映")
    func value_不同的列物件_各自對映() {
        // Given
        let cache = SharedRowCache<Row, Int>()
        let rows = [Row(), Row()]
        var mappingCount = 0
        cache.prepare(for: 1)

        // When
        let values = rows.map { row in
            cache.value(for: row) { _ in
                mappingCount += 1
                return mappingCount
            }
        }

        // Then
        #expect(values == [1, 2])
    }

    /// 驗證同一次建立的列在多次對映之間保留，中間沒有取用的列也一樣
    @Test("篩掉的列再出現時不重新對映")
    func prepare_同一次建立的列_保留沒有取用的列() {
        // Given
        let cache = SharedRowCache<Row, Int>()
        let filteredRow = Row()
        cache.prepare(for: 1)
        _ = cache.value(for: filteredRow) { _ in 1 }

        // When
        cache.prepare(for: 1)
        _ = cache.value(for: Row()) { _ in 2 }
        cache.prepare(for: 1)
        let value = cache.value(for: filteredRow) { _ in 3 }

        // Then
        #expect(value == 1)
    }

    /// 驗證重新建立過列時丟棄全部的對映結果，也不再持有之前的列
    @Test("重新建立過列時全部丟棄")
    func prepare_重新建立過列_丟棄並放開之前的列() {
        // Given
        let cache = SharedRowCache<Row, Int>()
        cache.prepare(for: 1)
        weak var releasedRow: Row?
        do {
            let row = Row()
            releasedRow = row
            _ = cache.value(for: row) { _ in 1 }
        }
        let isHeldBeforeRebuild = releasedRow != nil

        // When
        cache.prepare(for: 2)

        // Then
        #expect(isHeldBeforeRebuild)
        #expect(releasedRow == nil)
    }
}

// MARK: - Nested Types

private extension SharedRowCacheTests {

    /// 代替共用模組的列
    final class Row {}
}
