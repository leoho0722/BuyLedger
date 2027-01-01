//
//  SharedStoreEntry.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 某一刻父層持有的一個共用 Store
struct SharedStoreEntry<Event: SendableMetatype>: Identifiable, Sendable {

    // MARK: - Properties

    /// Store 的識別值
    let id: ObjectIdentifier

    /// 畫面目前是否正在呈現 sheet、alert 或確認對話框
    let isPresentingModal: @MainActor () -> Bool

    /// 父層移除元素的當下呼叫，之後的輸出只由 `finish` 取走
    let detach: @MainActor () -> Void

    /// 取完輸出並關閉 Store，回傳要補送給父層的事件
    let finish: @MainActor () -> [Event]

    // MARK: - Init

    /// 由元素保存的 handle 建立
    ///
    /// - Parameters:
    ///   - handle: 元素保存的 handle
    ///   - makeEvent: 把輸出轉成父層事件，和畫面取走輸出時用同一個函式
    init<ViewState, Intent, Output>(
        _ handle: SharedStoreHandle<ViewState, Intent, Output>,
        makeEvent: @escaping @MainActor (_ output: Output) -> Event
    ) where ViewState: SharedViewState, Intent: SendableMetatype, Output: SendableMetatype {
        id = handle.id
        isPresentingModal = { handle.host.viewState.isPresentingModal }
        detach = { handle.detach() }
        finish = { handle.close().map { makeEvent($0) } }
    }

    /// 由沒有輸出的元素保存的 handle 建立，關閉時沒有要補送的事件
    ///
    /// - Parameter handle: 元素保存的 handle
    init<ViewState: SharedViewState, Intent: SendableMetatype>(
        _ handle: SharedStoreHandle<ViewState, Intent, Never>
    ) {
        id = handle.id
        isPresentingModal = { handle.host.viewState.isPresentingModal }
        detach = { handle.detach() }
        finish = {
            // 輸出的型別是 `Never`，取走的清單一定是空的
            _ = handle.close()
            return []
        }
    }
}
