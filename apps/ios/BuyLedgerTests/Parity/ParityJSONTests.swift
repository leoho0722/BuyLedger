//
//  ParityJSONTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Testing

/// `ParityJSON` 的單元測試，涵蓋缺少的欄位、長度不同的陣列與浮點數的容許誤差
struct ParityJSONTests {

    /// 驗證任一邊缺少欄位或元素，或內容不同時，指出第一個不同的位置與雙方的內容
    ///
    /// - Parameter scenario: 雙方的內容與預期的差異
    @Test(arguments: [
        DifferenceScenario(
            committed: .object(["a": .bool(true), "b": .null]),
            current: .object(["b": .null]),
            expected: ParityJSON.Difference(path: "a", committed: .bool(true), current: nil)
        ),
        DifferenceScenario(
            committed: .object(["b": .null]),
            current: .object(["b": .null, "c": .null]),
            expected: ParityJSON.Difference(path: "c", committed: nil, current: .null)
        ),
        DifferenceScenario(
            committed: .object(["a": .array([.string("x"), .string("y")])]),
            current: .object(["a": .array([.string("x")])]),
            expected: ParityJSON.Difference(path: "a[1]", committed: .string("y"), current: nil)
        ),
        DifferenceScenario(
            committed: .array([.string("x")]),
            current: .array([.string("x"), .string("y")]),
            expected: ParityJSON.Difference(path: "[1]", committed: nil, current: .string("y"))
        ),
        DifferenceScenario(
            committed: .array([.object(["n": .string("1")])]),
            current: .array([.object(["n": .number(1)])]),
            expected: ParityJSON.Difference(
                path: "[0].n",
                committed: .string("1"),
                current: .number(1)
            )
        ),
    ])
    func firstDifference_內容不同_指出第一個不同的位置(scenario: DifferenceScenario) {
        // Given
        let committed = scenario.committed

        // When
        let difference = committed.firstDifference(from: scenario.current)

        // Then
        #expect(difference == scenario.expected)
    }

    /// 驗證浮點數的比例只差最後幾個位元時視為相同，整數與較大的差異仍視為不同
    ///
    /// - Parameters:
    ///   - committed: 對照檔內的數字
    ///   - current: 測試算出的數字
    ///   - isSame: 是否視為相同
    @Test(arguments: [
        (0.07, 0.069_999_999_999_999_99, true),
        (0.07, 0.070_000_001, false),
        (1_774_972_800_000, 1_774_972_800_001, false),
        (0, 0.000_000_000_000_1, false),
    ] as [(Double, Double, Bool)])
    func firstDifference_數字_只容許浮點數的誤差(committed: Double, current: Double, isSame: Bool) {
        // Given
        let node = ParityJSON.number(committed)

        // When
        let difference = node.firstDifference(from: .number(current))

        // Then
        #expect((difference == nil) == isSame)
    }
}

// MARK: - Nested Types

extension ParityJSONTests {

    /// 一組對照檔內容、測試算出的內容與預期的差異
    struct DifferenceScenario: Sendable {

        /// 對照檔內的內容
        let committed: ParityJSON

        /// 測試算出的內容
        let current: ParityJSON

        /// 預期的第一個差異
        let expected: ParityJSON.Difference
    }
}
