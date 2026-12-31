//
//  LookupNameOrderingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Testing

@testable import BuyLedger

/// `LookupNameOrdering` 的單元測試，涵蓋中文名稱的在地化排序與名稱中數字的數值比較
struct LookupNameOrderingTests {

    /// 驗證三個中文名稱在拼音與筆畫排序下，包材費在前、運費在後
    @Test
    func areInIncreasingOrder_三個中文名稱_排序為包材費金流手續費運費() {
        // Given
        let names = ["運費", "金流手續費", "包材費"]

        // When
        let sortedNames = names.sorted(by: LookupNameOrdering().areInIncreasingOrder)

        // Then
        #expect(sortedNames == ["包材費", "金流手續費", "運費"])
    }

    /// 驗證名稱含數字時，數字依數值比較而非依字元逐一比較
    @Test
    func areInIncreasingOrder_名稱含數字_數字依數值排序() {
        // Given
        let names = ["手續費10", "手續費2"]

        // When
        let sortedNames = names.sorted(by: LookupNameOrdering().areInIncreasingOrder)

        // Then
        #expect(sortedNames == ["手續費2", "手續費10"])
    }
}
