//
//  SharedStoreListTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `SharedStoreList` 與 `SharedStoreEntry` 的單元測試，比對同一次更新前後的兩份清單
@MainActor
struct SharedStoreListTests {

    /// 驗證只回傳前一份有、後一份沒有的項目
    @Test("移除中間的 Store 時只回傳它")
    func removed_後一份少了中間的項目_回傳它() {
        // Given
        let factory = MockSharedStoreFactory()
        let previous = makeList([factory.makeHandle(), factory.makeHandle(), factory.makeHandle()])
        let current = makeList([factory.handles[0], factory.handles[2]])

        // When
        let removed = previous.removed(comparedTo: current)

        // Then
        #expect(removed.map(\.id) == [factory.handles[1].id])
        #expect(previous != current)
    }

    /// 驗證換成另一個 Store 時回傳舊的那一個
    @Test("換成另一個 Store 時回傳舊的")
    func removed_換成另一個Store_回傳舊的() {
        // Given
        let factory = MockSharedStoreFactory()
        let previous = makeList([factory.makeHandle()])
        let current = makeList([factory.makeHandle()])

        // When
        let removed = previous.removed(comparedTo: current)

        // Then
        #expect(removed.map(\.id) == [factory.handles[0].id])
    }

    /// 驗證內容相同的兩份清單沒有移除的項目而且相等
    @Test("相同的 Store 沒有移除的項目")
    func removed_相同的項目_回傳空清單() {
        // Given
        let factory = MockSharedStoreFactory()
        let previous = makeList([factory.makeHandle(), factory.makeHandle()])
        let current = makeList(factory.handles)

        // When
        let removed = previous.removed(comparedTo: current)

        // Then
        #expect(removed.isEmpty)
        #expect(previous == current)
    }

    /// 驗證全部移除時依前一份的畫面順序回傳
    @Test("全部移除時依畫面順序回傳")
    func removed_全部移除_依畫面順序回傳() {
        // Given
        let factory = MockSharedStoreFactory()
        let previous = makeList([factory.makeHandle(), factory.makeHandle()])

        // When
        let removed = previous.removed(comparedTo: makeList([]))

        // Then
        #expect(removed.map(\.id) == factory.handles.map(\.id))
    }

    /// 驗證同樣的 Store 順序不同時不相等
    @Test("順序不同的清單不相等")
    func equality_順序不同_不相等() {
        // Given
        let factory = MockSharedStoreFactory()
        let first = factory.makeHandle()
        let second = factory.makeHandle()

        // When
        let isEqual = makeList([first, second]) == makeList([second, first])

        // Then
        #expect(!isEqual)
    }

    /// 驗證任何一個 Store 的畫面呈現 sheet 時回報呈現中，關閉後回報沒有
    @Test("任何一個畫面呈現 sheet 時回報呈現中")
    func isPresentingModal_其中一個畫面呈現sheet_回報呈現中() {
        // Given
        let factory = MockSharedStoreFactory()
        let list = makeList([factory.makeHandle(), factory.makeHandle()])

        // When
        let initial = list.isPresentingModal
        factory.handles[1].host.send(.textChanged("sheet"))
        let presenting = list.isPresentingModal
        factory.handles[1].host.send(.textChanged(""))
        let dismissed = list.isPresentingModal

        // Then
        #expect(!initial)
        #expect(presenting)
        #expect(!dismissed)
    }

    /// 驗證項目收尾時取完輸出、關閉 Store，回傳轉換後的父層事件
    @Test("項目收尾時取完輸出並關閉，回傳轉換後的事件")
    func finish_有等待中的輸出_關閉並回傳轉換後的事件() {
        // Given
        let factory = MockSharedStoreFactory()
        let handle = factory.makeHandle()
        factory.stores[0].emit("Amy")
        let entry = SharedStoreEntry(handle) { "父層收到 \($0)" }

        // When
        let actions = entry.finish()
        let repeated = entry.finish()

        // Then
        #expect(actions == ["父層收到 Amy"])
        #expect(repeated.isEmpty)
        #expect(factory.stores[0].closeCount == 1)
    }

    /// 驗證沒有輸出的 Store 收尾時只關閉，沒有要補送的事件
    @Test("沒有輸出的 Store 收尾時只關閉一次")
    func finish_沒有輸出的Store_關閉一次而且沒有事件() {
        // Given
        let factory = MockFxStoreFactory()
        let handle = factory.makeHandle()
        let entry = SharedStoreEntry<String>(handle)

        // When
        let actions = entry.finish()
        let repeated = entry.finish()

        // Then
        #expect(entry.id == handle.id)
        #expect(actions.isEmpty)
        #expect(repeated.isEmpty)
        #expect(factory.closeCounts == [1])
    }

    /// 驗證被移除的 Store 全部關閉之後，才依畫面順序處理它們剩下的輸出，留下的 Store 不受影響
    @Test("收尾時先關閉全部被移除的 Store，再依序處理輸出")
    func finishRemoved_移除兩個Store_全部關閉後才依序處理輸出() {
        // Given
        let factory = MockSharedStoreFactory()
        let previous = makeList([factory.makeHandle(), factory.makeHandle(), factory.makeHandle()])
        factory.stores[0].emit("留著")
        factory.stores[1].emit("Amy")
        factory.stores[1].emit("Bo")
        factory.stores[2].emit("Cat")
        var handled: [String] = []
        var closeCountsWhenHandled: [[Int]] = []

        // When
        previous.finishRemoved(comparedTo: makeList([factory.handles[0]])) { output in
            handled.append(output)
            closeCountsWhenHandled.append(factory.stores.map(\.closeCount))
        }

        // Then
        #expect(handled == ["Amy", "Bo", "Cat"])
        #expect(closeCountsWhenHandled == [[0, 1, 1], [0, 1, 1], [0, 1, 1]])
        #expect(factory.handles[0].close() == ["留著"])
    }

    /// 驗證沒有移除任何 Store 時，不關閉也不取走輸出
    @Test("沒有移除 Store 時不關閉也不處理輸出")
    func finishRemoved_沒有移除_不關閉也不處理輸出() {
        // Given
        let factory = MockSharedStoreFactory()
        let list = makeList([factory.makeHandle()])
        factory.stores[0].emit("Amy")
        var handled: [String] = []

        // When
        list.finishRemoved(comparedTo: list) { handled.append($0) }

        // Then
        #expect(handled.isEmpty)
        #expect(factory.stores[0].closeCount == 0)
        #expect(factory.handles[0].host.takeOutputs() == ["Amy"])
    }
}

// MARK: - Private Method

private extension SharedStoreListTests {

    /// 依 handle 順序建立清單，輸出原樣當成父層事件
    ///
    /// - Parameter handles: 依畫面順序的 handle
    /// - Returns: 清單
    func makeList(_ handles: [MockSharedStoreFactory.Handle]) -> SharedStoreList<String> {
        SharedStoreList(handles.map { handle in SharedStoreEntry(handle) { $0 } })
    }
}
