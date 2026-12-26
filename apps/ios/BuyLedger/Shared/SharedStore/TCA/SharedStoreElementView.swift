//
//  SharedStoreElementView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture
import SwiftUI

/// 顯示一個共用 Store 的導覽元素，把 Store 的每個輸出送成元素的 `.delegate`
struct SharedStoreElementView<
    ViewState: Equatable & SendableMetatype,
    Intent: SendableMetatype,
    Output: SendableMetatype,
    Content: View
>: View {

    // MARK: - Properties

    /// 導覽元素的 store
    private let store: StoreOf<SharedStoreElementFeature<ViewState, Intent, Output>>

    /// 以宿主與送出意圖的閉包建立畫面內容
    private let content: (
        SharedStoreHost<ViewState, Intent, Output>,
        @escaping @MainActor (Intent) -> Void
    ) -> Content

    // MARK: - Init

    /// 建立元素的畫面
    ///
    /// - Parameters:
    ///   - store: 導覽元素的 store
    ///   - content: 畫面內容；`host` 供讀取畫面的值與建立綁定，`send` 送出意圖並立即交出新的輸出
    init(
        store: StoreOf<SharedStoreElementFeature<ViewState, Intent, Output>>,
        @ViewBuilder content: @escaping (
            _ host: SharedStoreHost<ViewState, Intent, Output>,
            _ send: @escaping @MainActor (Intent) -> Void
        ) -> Content
    ) {
        self.store = store
        self.content = content
    }

    // MARK: - Body

    /// 容器負責訂閱，這裡只把輸出送進 TCA
    var body: some View {
        let store = self.store
        SharedStoreContainerView(
            handle: store.handle,
            onOutput: { output in
                store.send(.delegate(output))
            },
            content: content
        )
    }
}
