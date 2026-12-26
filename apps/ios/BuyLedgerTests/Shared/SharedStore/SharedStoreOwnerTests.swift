//
//  SharedStoreOwnerTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `SharedStoreOwner` 的單元測試，確認改變導覽時被移除的 Store 只關閉一次，剩下的輸出都送達
@MainActor
struct SharedStoreOwnerTests {

    // spectra-scenario: shared-presentation-store / An output emitted right before the element is removed
    // spectra-scenario: shared-presentation-store / Leaving a screen that still has an output
    // spectra-scenario: swift-export-interop / An element with a shared store is removed
    /// 驗證移除元素時先取走剩下的輸出、關閉 Store，再處理輸出
    @Test("移除前還沒取走的輸出送達一次，Store 關閉一次")
    func update_移除有輸出的Store_輸出送達一次並關閉一次() {
        // Given
        let factory = MockSharedStoreFactory()
        let owner = Owner(path: [factory.makeHandle()])
        factory.stores[0].emit("Amy")

        // When
        owner.update { owner.path = [] }

        // Then
        #expect(owner.received == ["Amy"])
        #expect(factory.stores[0].closeCount == 1)
    }

    // spectra-scenario: shared-presentation-store / An output emitted right before the element is removed
    /// 驗證元素移除之後，還沒消失的畫面醒來也取不走輸出
    @Test("移除之後畫面取不走輸出，同一個輸出不會處理兩次")
    func update_移除後畫面才取走輸出_畫面拿不到() {
        // Given
        let factory = MockSharedStoreFactory()
        let handle = factory.makeHandle()
        let owner = Owner(path: [handle])
        factory.stores[0].emit("Amy")
        var takenByView: [String] = []

        // When
        owner.update { owner.path = [] }
        handle.deliverOutputs { takenByView.append($0) }

        // Then
        #expect(takenByView.isEmpty)
        #expect(owner.received == ["Amy"])
    }

    // spectra-scenario: shared-presentation-store / The first output removes the element
    /// 驗證處理第一個輸出就移除元素時，第二個輸出仍依序送達一次
    @Test("第一個輸出移除元素時第二個仍送達一次")
    func deliverOutputs_第一個輸出移除元素_第二個仍送達一次() {
        // Given
        let factory = MockSharedStoreFactory()
        let handle = factory.makeHandle()
        let owner = Owner(path: [handle])
        owner.removalTrigger = "Amy"
        factory.stores[0].emit("Amy")
        factory.stores[0].emit("Bo")

        // When
        handle.deliverOutputs { owner.receive($0) }

        // Then
        #expect(owner.received == ["Amy", "Bo"])
        #expect(owner.path.isEmpty)
        #expect(factory.stores[0].closeCount == 1)
    }

    // spectra-scenario: shared-presentation-store / Replacing a presented item without dismissing it
    /// 驗證直接換成另一個元素時關閉舊的 Store，新的保持開啟
    @Test("直接換成另一個元素時只關閉舊的 Store")
    func update_換成另一個Store_只關閉舊的() {
        // Given
        let factory = MockSharedStoreFactory()
        let owner = Owner(path: [factory.makeHandle()])
        let replacement = factory.makeHandle()

        // When
        owner.update { owner.path = [replacement] }

        // Then
        #expect(factory.stores.map(\.closeCount) == [1, 0])
        #expect(owner.path == [replacement])
    }

    /// 驗證留在路徑裡的 Store 不關閉，它的輸出留給畫面取走
    @Test("留在路徑裡的 Store 不關閉，輸出留給畫面")
    func update_加入另一個Store_原本的不受影響() {
        // Given
        let factory = MockSharedStoreFactory()
        let first = factory.makeHandle()
        let owner = Owner(path: [first])
        factory.stores[0].emit("Amy")

        // When
        owner.update { owner.path = [first, factory.makeHandle()] }

        // Then
        #expect(owner.received.isEmpty)
        #expect(factory.stores.map(\.closeCount) == [0, 0])
        #expect(first.host.takeOutputs() == ["Amy"])
    }

    // spectra-scenario: shared-presentation-store / An ancestor removes the element before its screen appears
    /// 驗證上層一次移除多層時，還沒出現過的畫面也關閉
    @Test("上層清空路徑時每個 Store 各關閉一次")
    func update_清空路徑_每個Store各關閉一次() {
        // Given
        let factory = MockSharedStoreFactory()
        let owner = Owner(path: [factory.makeHandle(), factory.makeHandle()])

        // When
        owner.update { owner.path = [] }
        owner.update { owner.path = [] }

        // Then
        #expect(factory.stores.map(\.closeCount) == [1, 1])
    }
}

// MARK: - Nested Types

private extension SharedStoreOwnerTests {

    /// 只有一條導覽路徑的 Coordinator
    final class Owner: SharedStoreOwner {

        /// 目前的導覽路徑
        var path: [MockSharedStoreFactory.Handle]

        /// 收到這個輸出時清空路徑；`nil` 時不清空
        var removalTrigger: String?

        /// 依處理順序的輸出
        private(set) var received: [String] = []

        /// 路徑裡的所有共用 Store
        var sharedStores: SharedStoreList<String> {
            SharedStoreList(path.map { handle in SharedStoreEntry(handle) { $0 } })
        }

        /// 以指定的路徑建立
        ///
        /// - Parameter path: 一開始的導覽路徑
        init(path: [MockSharedStoreFactory.Handle]) {
            self.path = path
        }

        /// 記下輸出，需要時清空路徑
        ///
        /// - Parameter event: 收到的輸出
        func receive(_ event: String) {
            received.append(event)
            if event == removalTrigger {
                update { path = [] }
            }
        }
    }
}
