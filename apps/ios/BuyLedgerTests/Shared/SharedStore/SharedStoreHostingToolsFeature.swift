//
//  SharedStoreHostingToolsFeature.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture

@testable import BuyLedger

/// 壽命測試用的工具分頁，照更多頁的做法以導覽堆疊放共用 Store 的元素
@Reducer
struct SharedStoreHostingToolsFeature {

    // MARK: - Properties

    /// 建立一個新的 Store
    let makeHandle: @MainActor () -> MockSharedStoreFactory.Handle

    // MARK: - State

    /// 工具分頁的狀態
    @ObservableState
    struct State {

        /// 目前開啟的工具
        var path = StackState<Path.State>()

        /// 開啟工具；已經開著同一個工具時不重建
        ///
        /// - Parameters:
        ///   - tool: 要開啟的工具
        ///   - makeHandle: 確定要放入新元素時才呼叫
        mutating func open(
            _ tool: Tool,
            makeHandle: @escaping @MainActor () -> MockSharedStoreFactory.Handle
        ) {
            guard path.last?.tool != tool else {
                return
            }
            let element = ElementFeature.State(
                handle: MainActor.assumeIsolated { makeHandle() }
            )
            path.removeAll()
            path.append(tool.pathState(element))
        }
    }

    // MARK: - Action

    /// 工具分頁的事件
    enum Action {

        /// 選取或離開工具
        ///
        /// - Parameter tool: 選取的工具，`nil` 代表離開
        case toolSelected(Tool?)

        /// 堆疊內元素的事件
        ///
        /// - Parameter action: 堆疊事件
        case path(StackActionOf<Path>)

        /// 交給父層的結果
        ///
        /// - Parameter action: 要交給父層的結果
        case delegate(Delegate)

        /// 交給父層的結果
        @CasePathable
        enum Delegate {

            /// 工具發出的輸出
            ///
            /// - Parameters:
            ///   - tool: 發出輸出的工具
            ///   - value: 輸出
            case output(tool: Tool, value: String)
        }
    }

    // MARK: - Body

    /// 堆疊元素移除時的關閉由父層最外層的比對處理
    var body: some ReducerOf<Self> {
        Reduce(core)
            .forEach(\.path, action: \.path)
    }
}

// MARK: - Nested Types

extension SharedStoreHostingToolsFeature {

    /// 元素的 reducer
    typealias ElementFeature = SharedStoreElementFeature<
        MockSharedStore.ViewState,
        MockSharedStore.Intent,
        String
    >

    /// 可以開啟的工具
    enum Tool: String {

        /// 客戶
        case customers

        /// 報價
        case quotes

        /// 把元素包成對應工具的堆疊狀態
        ///
        /// - Parameter element: 元素的狀態
        /// - Returns: 堆疊狀態
        func pathState(
            _ element: ElementFeature.State
        ) -> Path.State {
            switch self {
            case .customers:
                .customers(element)

            case .quotes:
                .quotes(element)
            }
        }
    }

    /// 堆疊可以放的元素
    @Reducer
    enum Path {

        /// 客戶工具
        ///
        /// - Parameter feature: 共用 Store 的元素
        case customers(ElementFeature)

        /// 報價工具
        ///
        /// - Parameter feature: 共用 Store 的元素
        case quotes(ElementFeature)
    }
}

// MARK: - Internal Method

extension SharedStoreHostingToolsFeature {

    /// 把工具的輸出轉成父層事件，收到 `.delegate` 與移除元素時補送都經過這裡
    ///
    /// - Parameters:
    ///   - tool: 發出輸出的工具
    ///   - output: 輸出
    /// - Returns: 交給父層的事件
    static func action(for tool: Tool, output: String) -> Action {
        .delegate(.output(tool: tool, value: output))
    }
}

// MARK: - Private Method

private extension SharedStoreHostingToolsFeature {

    /// 依收到的事件更新工具分頁
    ///
    /// - Parameters:
    ///   - state: 工具分頁的狀態
    ///   - action: 收到的事件
    /// - Returns: 接下來要執行的 Effect
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .toolSelected(let tool):
            guard let tool else {
                state.path.removeAll()
                return .none
            }
            state.open(tool, makeHandle: makeHandle)
            return .none

        case .path(.element(_, .customers(.delegate(let output)))):
            return .send(Self.action(for: .customers, output: output))

        case .path(.element(_, .quotes(.delegate(let output)))):
            return .send(Self.action(for: .quotes, output: output))

        case .path, .delegate:
            return .none
        }
    }
}

// MARK: - Path.State

extension SharedStoreHostingToolsFeature.Path.State {

    /// 這個元素的工具
    var tool: SharedStoreHostingToolsFeature.Tool {
        switch self {
        case .customers:
            .customers

        case .quotes:
            .quotes
        }
    }

    /// 這個元素持有的 Store
    var handle: MockSharedStoreFactory.Handle {
        switch self {
        case .customers(let element), .quotes(let element):
            element.handle
        }
    }
}
