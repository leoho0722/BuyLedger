//
//  SharedStoreLifetimeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// 以執行中的 TCA `Store` 與 scope 確認移除元素時共用 Store 只關閉一次、輸出送達父層
///
/// 放入堆疊元素或 destination 時 TCA 會啟動一個到元素移除才結束的 effect，所以只等移除元素的送出
@MainActor
struct SharedStoreLifetimeTests {

    /// 驗證堆疊元素、常駐分頁與 destination 移除後 Store 各關閉一次
    ///
    /// - Parameter shape: 宿主形狀
    @Test("移除元素後 Store 關閉一次", .timeLimit(.minutes(1)), arguments: Shape.allCases)
    func remove_移除元素_Store關閉一次(shape: Shape) async {
        // Given
        let factory = MockSharedStoreFactory()
        let store = makeStore(factory)
        store.send(shape.openAction)

        // When
        await store.send(shape.removeAction).finish()
        await store.send(.tabSelected(.orders)).finish()

        // Then
        #expect(closeCounts(factory) == [1])
    }

    /// 驗證移除時還沒取走的輸出以父層事件送達一次
    ///
    /// - Parameter shape: 宿主形狀
    // spectra-scenario: shared-presentation-store / An output emitted right before the element is removed
    @Test("移除前還沒取走的輸出送達父層一次", .timeLimit(.minutes(1)), arguments: Shape.allCases)
    func remove_有還沒取走的輸出_送達父層一次(shape: Shape) async {
        // Given
        let factory = MockSharedStoreFactory()
        let store = makeStore(factory)
        store.send(shape.openAction)
        factory.stores[0].emit("Amy")

        // When
        await store.send(shape.removeAction).finish()

        // Then
        #expect(store.received == ["\(shape.outputSource):Amy"])
        #expect(closeCounts(factory) == [1])
    }

    /// 驗證元素移除後、收尾執行前，畫面的訂閱醒來也取不走輸出，輸出仍送達父層
    ///
    /// - Parameter shape: 宿主形狀
    /// - Throws: 找不到元素的 store 時丟出
    // spectra-scenario: shared-presentation-store / An output emitted right before the element is removed
    @Test(
        "移除後畫面的訂閱才醒來時輸出仍送達父層",
        .timeLimit(.minutes(1)),
        arguments: Shape.allCases
    )
    func remove_收尾前畫面的訂閱醒來_輸出仍送達父層(shape: Shape) async throws {
        // Given
        let factory = MockSharedStoreFactory()
        let store = makeStore(factory)
        store.send(shape.openAction)
        let handle = try #require(elementStore(shape, in: store)).handle
        factory.stores[0].emit("Amy")
        var takenByView: [String] = []

        // When
        let removal = store.send(shape.removeAction)
        handle.deliverOutputs(to: { takenByView.append($0) })
        await removal.finish()

        // Then
        #expect(takenByView.isEmpty)
        #expect(store.received == ["\(shape.outputSource):Amy"])
    }

    /// 驗證第一個輸出讓父層移除元素時，第二個輸出由收尾補送，兩個都送達父層一次
    ///
    /// - Parameter shape: 宿主形狀
    /// - Throws: 找不到元素的 store 時丟出
    // spectra-scenario: shared-presentation-store / The first output removes the element
    @Test(
        "第一個輸出移除元素時第二個仍送達父層",
        .timeLimit(.minutes(1)),
        arguments: Shape.allCases
    )
    func deliverOutputs_第一個輸出移除元素_第二個由收尾補送(shape: Shape) async throws {
        // Given
        let factory = MockSharedStoreFactory()
        let store = makeStore(factory)
        store.send(shape.openAction)
        let element = try #require(elementStore(shape, in: store))
        factory.stores[0].emit("Amy")
        factory.stores[0].emit("Bo")
        var removals: [StoreTask] = []

        // When
        element.handle.deliverOutputs { output in
            element.send(.delegate(output))
            removals.append(store.send(shape.removeAction))
        }
        for removal in removals {
            await removal.finish()
        }

        // Then
        #expect(removals.count == 1)
        #expect(store.received == ["\(shape.outputSource):Amy", "\(shape.outputSource):Bo"])
        #expect(closeCounts(factory) == [1])
    }

    /// 驗證畫面還在時經 `.delegate` 送達的，和移除時補送的是同一個父層事件
    ///
    /// - Parameter shape: 宿主形狀
    /// - Throws: 找不到元素的 store 時丟出
    @Test(
        "經 delegate 與移除時補送的是同一個父層事件",
        .timeLimit(.minutes(1)),
        arguments: Shape.allCases
    )
    func delegate_畫面還在時送出輸出_和移除時補送的是同一個父層事件(shape: Shape) async throws {
        // Given
        let factory = MockSharedStoreFactory()
        let store = makeStore(factory)
        store.send(shape.openAction)
        let element = try #require(elementStore(shape, in: store))

        // When
        factory.stores[0].emit("Amy")
        for output in element.handle.host.takeOutputs() {
            await element.send(.delegate(output)).finish()
        }
        factory.stores[0].emit("Bo")
        await store.send(shape.removeAction).finish()

        // Then
        #expect(store.received == ["\(shape.outputSource):Amy", "\(shape.outputSource):Bo"])
    }

    /// 驗證直接換成另一個元素時關閉舊的 Store，新的保持開啟
    ///
    /// - Parameter shape: 能直接換成另一個元素的宿主形狀
    /// - Throws: 這種形狀沒有替換事件時丟出
    // spectra-scenario: shared-presentation-store / Replacing a presented item without dismissing it
    @Test(
        "直接換成另一個元素時關閉舊的 Store",
        .timeLimit(.minutes(1)),
        arguments: [Shape.stack, Shape.destination]
    )
    func replace_直接換成另一個元素_舊的關閉一次(shape: Shape) async throws {
        // Given
        let factory = MockSharedStoreFactory()
        let store = makeStore(factory)
        store.send(shape.openAction)
        let replaceAction = try #require(shape.replaceAction)

        // When
        store.send(replaceAction)
        await factory.stores[0].closed.wait()

        // Then
        #expect(closeCounts(factory) == [1, 0])
    }

    /// 驗證重選已經開著的工具不建立新的 Store
    // spectra-scenario: shared-presentation-store / Selecting the tool that is already open
    @Test("重選同一個工具不重建", .timeLimit(.minutes(1)))
    func toolSelected_重選同一個工具_不重建() async {
        // Given
        let factory = MockSharedStoreFactory()
        let store = makeStore(factory)
        store.send(.tools(.toolSelected(.customers)))

        // When
        store.send(.tools(.toolSelected(.customers)))

        // Then
        #expect(closeCounts(factory) == [0])
    }

    /// 驗證切到別的分頁再切回時仍是同一個 Store，沒有關閉
    ///
    /// - Throws: 找不到元素的 store 時丟出
    // spectra-scenario: shared-presentation-store / Switching tabs and back
    @Test("切分頁再切回是同一個 Store", .timeLimit(.minutes(1)))
    func tabSelected_切到別的分頁再切回_沿用同一個實例() async throws {
        // Given
        let factory = MockSharedStoreFactory()
        let store = makeStore(factory)
        store.send(.tools(.toolSelected(.customers)))
        let before = try #require(elementStore(.stack, in: store)).handle

        // When
        await store.send(.tabSelected(.orders)).finish()
        await store.send(.tabSelected(.tools)).finish()

        // Then
        let after = try #require(elementStore(.stack, in: store)).handle
        #expect(before === after)
        #expect(closeCounts(factory) == [0])
    }

    /// 驗證關卡還沒 `ready` 時沒有常駐 Store，重複收到 `ready` 只建立一次
    // spectra-scenario: shared-presentation-store / The gate is not ready yet
    // spectra-scenario: shared-presentation-store / The gate becomes ready twice
    @Test("常駐分頁收到兩次 ready 只建立一次", .timeLimit(.minutes(1)))
    func gateChanged_重複收到ready_常駐Store只建立一次() async {
        // Given
        let factory = MockSharedStoreFactory()
        let store = makeStore(factory)
        await store.send(.gateChanged(.blocked)).finish()
        #expect(factory.stores.isEmpty)

        // When
        await store.send(.gateChanged(.ready)).finish()
        await store.send(.gateChanged(.ready)).finish()

        // Then
        #expect(closeCounts(factory) == [0])
    }

    /// 驗證畫面還沒出現時，上層清空堆疊也會關閉 Store
    // spectra-scenario: shared-presentation-store / An ancestor removes the element before its screen appears
    @Test("上層清空堆疊時還沒出現的畫面也會關閉", .timeLimit(.minutes(1)))
    func toolsCleared_畫面還沒出現_關閉一次() async {
        // Given
        let factory = MockSharedStoreFactory()
        let store = makeStore(factory)
        store.send(.tools(.toolSelected(.customers)))

        // When
        await store.send(.toolsCleared).finish()

        // Then
        #expect(store.tools.path.isEmpty)
        #expect(closeCounts(factory) == [1])
    }

    /// 驗證系統返回時 Store 關閉一次，畫面的內容停在最後的值
    ///
    /// - Throws: 找不到元素時丟出
    // spectra-scenario: shared-presentation-store / Popping the customers screen
    @Test("系統返回時關閉一次並保留最後的內容", .timeLimit(.minutes(1)))
    func popFrom_系統返回_關閉一次且保留內容() async throws {
        // Given
        let factory = MockSharedStoreFactory()
        let store = makeStore(factory)
        store.send(.tools(.toolSelected(.customers)))
        let handle = try #require(elementStore(.stack, in: store)).handle
        handle.host.send(.textChanged("Amy"))
        let id = try #require(store.tools.path.ids.last)

        // When
        await store.send(.tools(.path(.popFrom(id: id)))).finish()
        handle.host.send(.textChanged("Bo"))

        // Then
        #expect(closeCounts(factory) == [1])
        #expect(handle.host.viewState.text == "Amy")
    }

    /// 驗證拿掉最外層的 `onChange` 時移除元素不會關閉 Store，上面的關閉測試因此會失敗
    ///
    /// - Parameter shape: 宿主形狀
    @Test("沒有最外層的比對時 Store 不會關閉", .timeLimit(.minutes(1)), arguments: Shape.allCases)
    func remove_沒有最外層的比對_Store不會關閉(shape: Shape) async {
        // Given
        let factory = MockSharedStoreFactory()
        let store = makeStore(factory, closesRemovedStores: false)
        store.send(shape.openAction)
        factory.stores[0].emit("Amy")

        // When
        await store.send(shape.removeAction).finish()

        // Then
        #expect(closeCounts(factory) == [0])
        #expect(store.received.isEmpty)
    }

    /// 驗證元素的 view 把收到的輸出送成元素的 `.delegate`，父層收到一次
    ///
    /// - Throws: 找不到元素的 store 或沒有可用的視窗場景時丟出
    @Test("元素的 view 把輸出送成 delegate", .timeLimit(.minutes(1)))
    func body_元素view收到輸出_送成delegate給父層() async throws {
        // Given
        let factory = MockSharedStoreFactory()
        let store = makeStore(factory)
        store.send(.tools(.toolSelected(.customers)))
        let element = try #require(elementStore(.stack, in: store))
        let window = try await ViewLayoutMeasurementSupport.show(
            SharedStoreElementView(store: element) { _, _ in
                Color.clear
            }
        )
        defer {
            window.isHidden = true
            window.rootViewController = nil
        }
        await factory.stores[0].observed.wait()

        // When
        factory.stores[0].emit("Amy")

        // Then
        #expect(store.received == ["customers:Amy"])
        #expect(closeCounts(factory) == [0])
    }
}

// MARK: - Nested Types

extension SharedStoreLifetimeTests {

    /// 三種宿主形狀
    enum Shape: CaseIterable, Sendable {

        /// 堆疊元素
        case stack

        /// 常駐分頁
        case resident

        /// destination 的項目
        case destination

        /// 放入元素的事件
        var openAction: SharedStoreHostingRootFeature.Action {
            switch self {
            case .stack:
                .tools(.toolSelected(.customers))

            case .resident:
                .gateChanged(.ready)

            case .destination:
                .sheetRequested
            }
        }

        /// 移除元素的事件
        var removeAction: SharedStoreHostingRootFeature.Action {
            switch self {
            case .stack:
                .tools(.toolSelected(nil))

            case .resident:
                .gateChanged(.preparing)

            case .destination:
                .destination(.dismiss)
            }
        }

        /// 直接換成另一個元素的事件；常駐分頁只有一個元素，沒有這種事件
        var replaceAction: SharedStoreHostingRootFeature.Action? {
            switch self {
            case .stack:
                .tools(.toolSelected(.quotes))

            case .resident:
                nil

            case .destination:
                .sheetRequested
            }
        }

        /// 父層收到這種元素的輸出時記下的來源
        var outputSource: String {
            switch self {
            case .stack:
                "customers"

            case .resident:
                "resident"

            case .destination:
                "sheet"
            }
        }
    }
}

// MARK: - Private Method

private extension SharedStoreLifetimeTests {

    /// 建立執行中的根功能 store
    ///
    /// - Parameters:
    ///   - factory: 建立並持有 Store 替身
    ///   - closesRemovedStores: 是否有最外層的比對
    /// - Returns: 根功能的 store
    func makeStore(
        _ factory: MockSharedStoreFactory,
        closesRemovedStores: Bool = true
    ) -> StoreOf<SharedStoreHostingRootFeature> {
        Store(initialState: SharedStoreHostingRootFeature.State()) {
            SharedStoreHostingRootFeature(
                makeHandle: { factory.makeHandle() },
                closesRemovedStores: closesRemovedStores
            )
        }
    }

    /// 依建立順序的關閉次數
    ///
    /// - Parameter factory: 建立 Store 替身的工廠
    /// - Returns: 每個 Store 的關閉次數
    func closeCounts(_ factory: MockSharedStoreFactory) -> [Int] {
        factory.stores.map { $0.closeCount }
    }

    /// 以 scope 取得目前放著的元素 store，和畫面取得的方式相同
    ///
    /// - Parameters:
    ///   - shape: 宿主形狀
    ///   - store: 根功能的 store
    /// - Returns: 元素的 store，沒有元素時為 `nil`
    func elementStore(
        _ shape: Shape,
        in store: StoreOf<SharedStoreHostingRootFeature>
    ) -> StoreOf<SharedStoreHostingRootFeature.ElementFeature>? {
        switch shape {
        case .stack:
            guard let id = store.tools.path.ids.last,
                let pathStore = store.scope(\.tools.path[id: id], action: \.tools.path[id: id])
            else {
                return nil
            }
            switch pathStore.case {
            case .customers(let element), .quotes(let element):
                return element
            }

        case .resident:
            return store.scope(\.resident, action: \.resident)

        case .destination:
            return store.scope(\.destination?.sheet, action: \.destination.sheet)
        }
    }
}
