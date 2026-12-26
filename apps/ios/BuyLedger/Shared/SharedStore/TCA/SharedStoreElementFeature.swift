//
//  SharedStoreElementFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture

/// 只保存一個共用 Store 的導覽元素，把 Store 的輸出變成父層收得到的事件
///
/// 元素沒有自己的邏輯；父層移除它時以 `SharedStoreList` 比對出來並關閉 Store
@Reducer
struct SharedStoreElementFeature<
    ViewState: Equatable & SendableMetatype,
    Intent: SendableMetatype,
    Output: SendableMetatype
> {

    // MARK: - State

    /// 導覽元素的狀態
    @ObservableState
    struct State: Equatable, Identifiable {

        /// 元素持有的 Store
        let handle: SharedStoreHandle<ViewState, Intent, Output>

        /// 以 Store 的識別值區分元素
        var id: ObjectIdentifier {
            handle.id
        }
    }

    // MARK: - Action

    /// 導覽元素的事件
    enum Action {

        /// Store 的一個輸出，由元素的 View 送出、父層處理
        ///
        /// - Parameter output: Store 發出的輸出
        case delegate(Output)
    }

    // MARK: - Body

    /// 元素不處理任何事件
    var body: some ReducerOf<Self> {
        EmptyReducer()
    }
}
