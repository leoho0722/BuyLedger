//
//  SharedStoreSource.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 宿主需要的 Kotlin Store 入口
///
/// 匯出的 Store 不能遵循帶 associated type 的 Swift 協定，所以以閉包傳入；測試以閉包建立替身
@MainActor
struct SharedStoreSource<ViewState, Intent, Output> where ViewState: SharedViewState, Intent: SendableMetatype, Output: SendableMetatype {

    // MARK: - Properties

    /// 讀取目前的 Kotlin 狀態
    ///
    /// 和 `previous` 是同一個物件時回傳 `nil`；`previous` 為 `nil` 時一定有結果
    let readIfChanged: @MainActor (
        _ previous: AnyObject?
    ) -> (state: AnyObject, viewState: ViewState)?

    /// 送出意圖，返回前 Kotlin 的狀態已更新
    let send: @MainActor (_ intent: Intent) -> Void

    /// 取走等待中的輸出，每個輸出只回傳一次
    let takeOutputs: @MainActor () -> [Output]

    /// 訂閱狀態串流，元素只當成狀態可能改變的通知
    let observeState: Observe

    /// 訂閱「有輸出等待」的通知
    let observeOutputs: Observe

    /// 關閉 Store，重複呼叫沒有作用
    let close: @MainActor () -> Void

    // MARK: - Init

    /// 由共用 Store 的成員建立
    ///
    /// - Parameters:
    ///   - currentState: 讀取目前的 Kotlin 狀態
    ///   - makeViewState: 把 Kotlin 狀態對映成畫面的值
    ///   - send: 送出意圖
    ///   - takeOutputs: 取走等待中的輸出並轉成 Swift 的值
    ///   - observeState: 訂閱狀態串流
    ///   - observeOutputs: 訂閱「有輸出等待」的通知
    ///   - close: 關閉 Store
    init<StoreState: AnyObject & SendableMetatype>(
        currentState: @escaping @MainActor () -> StoreState,
        makeViewState: @escaping @MainActor (_ state: StoreState) -> ViewState,
        send: @escaping @MainActor (_ intent: Intent) -> Void,
        takeOutputs: @escaping @MainActor () -> [Output],
        observeState: @escaping Observe,
        observeOutputs: @escaping Observe,
        close: @escaping @MainActor () -> Void
    ) {
        readIfChanged = { previous in
            let state = currentState()
            guard state !== previous else {
                return nil
            }
            return (state: state, viewState: makeViewState(state))
        }
        self.send = send
        self.takeOutputs = takeOutputs
        self.observeState = observeState
        self.observeOutputs = observeOutputs
        self.close = close
    }
}

// MARK: - Nested Types

extension SharedStoreSource {

    /// 每次通知呼叫 `onChange`，直到呼叫的 `Task` 取消
    typealias Observe = @MainActor (_ onChange: @escaping @MainActor () -> Void) async -> Void
}
