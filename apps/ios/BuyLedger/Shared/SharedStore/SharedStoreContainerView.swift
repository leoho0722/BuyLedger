//
//  SharedStoreContainerView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import SwiftUI

/// 顯示一個共用 Store 的容器：畫面在時訂閱狀態與輸出，並把每個輸出交給 `onOutput`
///
/// 離開畫面時停止訂閱但不關閉 Store；換成另一個 handle 時內容跟著重建
struct SharedStoreContainerView<ViewState, Intent, Output, Content>: View where ViewState: SharedViewState, Intent: SendableMetatype, Output: SendableMetatype, Content: View {

    // MARK: - Properties

    /// 要顯示的 Store
    private let handle: SharedStoreHandle<ViewState, Intent, Output>

    /// 處理一個輸出
    private let onOutput: @MainActor (Output) -> Void

    /// 以宿主與送出意圖的閉包建立畫面內容
    private let content: (
        SharedStoreHost<ViewState, Intent, Output>,
        @escaping @MainActor (Intent) -> Void
    ) -> Content

    // MARK: - Init

    /// 建立容器
    ///
    /// - Parameters:
    ///   - handle: 要顯示的 Store
    ///   - onOutput: 處理一個輸出，每個輸出只呼叫一次
    ///   - content: 畫面內容；`host` 供讀取畫面的值與建立綁定，`send` 送出意圖並立即交出新的輸出
    init(
        handle: SharedStoreHandle<ViewState, Intent, Output>,
        onOutput: @escaping @MainActor (Output) -> Void,
        @ViewBuilder content: @escaping (
            _ host: SharedStoreHost<ViewState, Intent, Output>,
            _ send: @escaping @MainActor (Intent) -> Void
        ) -> Content
    ) {
        self.handle = handle
        self.onOutput = onOutput
        self.content = content
    }

    // MARK: - Body

    /// 內容以 handle 的識別值區分，訂閱隨畫面出現與消失開始與停止
    var body: some View {
        let handle = self.handle
        let onOutput = self.onOutput
        content(handle.host) { intent in
            handle.host.send(intent)
            handle.deliverOutputs(to: onOutput)
        }
        .id(handle.id)
        .task(id: handle.id) {
            await handle.host.observe {
                handle.deliverOutputs(to: onOutput)
            }
        }
    }
}
