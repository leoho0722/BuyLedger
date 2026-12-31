//
//  SharedStoreSource+KotlinFlow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import KotlinCoroutineSupport

// MARK: - Init

extension SharedStoreSource {

    /// 由共用 Store 的成員與兩個串流建立，每個畫面的 Store 都用這個入口
    ///
    /// 串流的元素只當成通知，值一律由 `currentState` 與 `takeOutputs` 重讀
    ///
    /// - Parameters:
    ///   - state: 狀態的串流
    ///   - outputSequence: 輸出總數的串流
    ///   - currentState: 讀取目前的 Kotlin 狀態
    ///   - makeViewState: 把 Kotlin 狀態對映成畫面的值
    ///   - send: 送出意圖
    ///   - takeOutputs: 取走等待中的輸出並轉成 Swift 的值
    ///   - close: 關閉 Store
    init<StoreState: AnyObject & SendableMetatype>(
        state: any KotlinTypedFlow<StoreState>,
        outputSequence: any KotlinTypedFlow<Int64>,
        currentState: @escaping @MainActor () -> StoreState,
        makeViewState: @escaping @MainActor (_ state: StoreState) -> ViewState,
        send: @escaping @MainActor (_ intent: Intent) -> Void,
        takeOutputs: @escaping @MainActor () -> [Output],
        close: @escaping @MainActor () -> Void
    ) {
        self.init(
            currentState: currentState,
            makeViewState: makeViewState,
            send: send,
            takeOutputs: takeOutputs,
            observeState: { await state.notifyChanges(to: $0) },
            observeOutputs: { await outputSequence.notifyChanges(to: $0) },
            close: close
        )
    }
}

// MARK: - Private Method

private extension KotlinTypedFlow {

    /// 每收到一個元素呼叫一次，直到呼叫的 `Task` 取消
    ///
    /// - Parameter onChange: 收到元素時呼叫
    @MainActor
    func notifyChanges(to onChange: @MainActor () -> Void) async {
        do {
            for try await _ in asAsyncSequence() {
                onChange()
            }
        } catch {
            // Store 的串流本身不會失敗，只會因為取消而結束
        }
    }
}
