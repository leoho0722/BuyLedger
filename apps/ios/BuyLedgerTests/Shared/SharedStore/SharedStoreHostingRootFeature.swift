//
//  SharedStoreHostingRootFeature.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture

@testable import BuyLedger

/// 壽命測試用的根功能，放堆疊元素、常駐分頁與 destination 三種宿主形狀
///
/// 和正式的根功能一樣，以最外層的 `onChange` 關閉被移除的 Store
@Reducer
struct SharedStoreHostingRootFeature {

    // MARK: - Properties

    /// 建立一個新的 Store
    let makeHandle: @MainActor () -> MockSharedStoreFactory.Handle

    /// 關掉時不比對移除的 Store，用來確認關閉依賴最外層的 `onChange`
    var closesRemovedStores = true

    // MARK: - State

    /// 根功能的狀態
    @ObservableState
    struct State {

        /// 工具分頁
        var tools = SharedStoreHostingToolsFeature.State()

        /// 啟動關卡
        var gate = Gate.preparing

        /// 常駐分頁的元素，只在關卡 `ready` 時存在
        var resident: ElementFeature.State?

        /// 呈現中的項目
        @Presents var destination: Destination.State?

        /// 目前的分頁
        var selectedTab = Tab.tools

        /// 收到的輸出，前面加上來源
        var received: [String] = []

        /// 目前 state 裡所有的共用 Store，依畫面順序
        var sharedStores: SharedStoreList<SharedStoreHostingRootFeature.Action> {
            var entries: [SharedStoreEntry<SharedStoreHostingRootFeature.Action>] = []
            if let resident {
                entries.append(
                    SharedStoreEntry(resident.handle) {
                        SharedStoreHostingRootFeature.action(forResident: $0)
                    }
                )
            }
            for element in tools.path {
                let tool = element.tool
                entries.append(
                    SharedStoreEntry(element.handle) {
                        SharedStoreHostingRootFeature.Action.tools(
                            SharedStoreHostingToolsFeature.action(for: tool, output: $0)
                        )
                    }
                )
            }
            if let destination {
                switch destination {
                case .sheet(let element):
                    entries.append(
                        SharedStoreEntry(element.handle) {
                            SharedStoreHostingRootFeature.action(forSheet: $0)
                        }
                    )
                }
            }
            return SharedStoreList(entries)
        }
    }

    // MARK: - Action

    /// 根功能的事件
    enum Action {

        /// 工具分頁的事件
        ///
        /// - Parameter action: 工具分頁的事件
        case tools(SharedStoreHostingToolsFeature.Action)

        /// 啟動關卡改變
        ///
        /// - Parameter gate: 新的關卡
        case gateChanged(Gate)

        /// 切換分頁
        ///
        /// - Parameter tab: 新的分頁
        case tabSelected(Tab)

        /// 呈現一個新的項目，已經呈現時直接換掉
        case sheetRequested

        /// 上層清空工具分頁的堆疊
        case toolsCleared

        /// 常駐分頁元素的事件
        ///
        /// - Parameter action: 元素事件
        case resident(ElementFeature.Action)

        /// 呈現項目的事件
        ///
        /// - Parameter action: 呈現事件
        case destination(PresentationAction<Destination.Action>)

        /// 常駐分頁的輸出
        ///
        /// - Parameter value: 輸出
        case residentOutput(String)

        /// 呈現項目的輸出
        ///
        /// - Parameter value: 輸出
        case sheetOutput(String)
    }

    // MARK: - Body

    /// 比對移除的 Store 放在最外層、也是最後一個修飾
    var body: some ReducerOf<Self> {
        let makeHandle = self.makeHandle
        let closesRemovedStores = self.closesRemovedStores
        CombineReducers {
            Scope(state: \.tools, action: \.tools) {
                SharedStoreHostingToolsFeature(makeHandle: makeHandle)
            }
            Reduce(core)
        }
        .ifLet(\.resident, action: \.resident) {
            ElementFeature()
        }
        .ifLet(\.$destination, action: \.destination)
        .onChange(of: \.gate) { _, state in
            guard state.gate == .ready else {
                state.resident = nil
                return .none
            }
            if state.resident == nil {
                state.resident = ElementFeature.State(
                    handle: MainActor.assumeIsolated { makeHandle() }
                )
            }
            return .none
        }
        .onChange(of: \.sharedStores) { previous, state in
            guard closesRemovedStores else {
                return .none
            }
            return .finishSharedStores(previous.removed(comparedTo: state.sharedStores))
        }
    }
}

// MARK: - Nested Types

extension SharedStoreHostingRootFeature {

    /// 元素的 reducer
    typealias ElementFeature = SharedStoreHostingToolsFeature.ElementFeature

    /// 啟動關卡
    enum Gate {

        /// 準備中
        case preparing

        /// 擋住介面
        case blocked

        /// 可以使用
        case ready
    }

    /// 分頁
    enum Tab {

        /// 工具
        case tools

        /// 訂單
        case orders
    }

    /// 可以呈現的項目
    @Reducer
    enum Destination {

        /// 放共用 Store 的 sheet
        ///
        /// - Parameter feature: 共用 Store 的元素
        case sheet(ElementFeature)
    }
}

// MARK: - Internal Method

extension SharedStoreHostingRootFeature {

    /// 把常駐分頁的輸出轉成根功能事件，收到 `.delegate` 與移除元素時補送都經過這裡
    ///
    /// - Parameter output: 輸出
    /// - Returns: 根功能事件
    static func action(forResident output: String) -> Action {
        .residentOutput(output)
    }

    /// 把呈現項目的輸出轉成根功能事件，收到 `.delegate` 與移除元素時補送都經過這裡
    ///
    /// - Parameter output: 輸出
    /// - Returns: 根功能事件
    static func action(forSheet output: String) -> Action {
        .sheetOutput(output)
    }
}

// MARK: - Private Method

private extension SharedStoreHostingRootFeature {

    /// 依收到的事件更新根功能
    ///
    /// - Parameters:
    ///   - state: 根功能的狀態
    ///   - action: 收到的事件
    /// - Returns: 接下來要執行的 Effect
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .tools(.delegate(.output(let tool, let value))):
            state.received.append("\(tool.rawValue):\(value)")
            return .none

        case .gateChanged(let gate):
            state.gate = gate
            return .none

        case .tabSelected(let tab):
            state.selectedTab = tab
            return .none

        case .sheetRequested:
            let makeHandle = self.makeHandle
            state.destination = .sheet(
                ElementFeature.State(handle: MainActor.assumeIsolated { makeHandle() })
            )
            return .none

        case .toolsCleared:
            state.tools.path.removeAll()
            return .none

        case .resident(.delegate(let output)):
            return .send(Self.action(forResident: output))

        case .destination(.presented(.sheet(.delegate(let output)))):
            return .send(Self.action(forSheet: output))

        case .residentOutput(let value):
            state.received.append("resident:\(value)")
            return .none

        case .sheetOutput(let value):
            state.received.append("sheet:\(value)")
            return .none

        case .tools, .destination:
            return .none
        }
    }
}
