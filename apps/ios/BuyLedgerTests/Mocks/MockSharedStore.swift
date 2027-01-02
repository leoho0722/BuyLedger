//
//  MockSharedStore.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

/// Kotlin 共用 Store 的替身，以閉包接成 `SharedStoreSource`，照 Store 的契約行動並記下呼叫
///
/// 狀態和 Kotlin 一樣每次改變都換成新物件，狀態的通知何時送達由測試決定
@MainActor
final class MockSharedStore {

    // MARK: - Properties

    /// 目前的狀態物件
    private(set) var snapshot = Snapshot(text: "", revision: 0)

    /// 每次對映時的狀態文字，依對映順序
    private(set) var mappedTexts: [String] = []

    /// 關閉的次數
    private(set) var closeCount = 0

    /// 狀態與輸出各有這麼多個訂閱者時送出
    let observed = Signal()

    /// 關閉時送出
    let closed = Signal()

    /// `observed` 要等到的訂閱者數
    private let expectedObservers: Int

    /// 等待取走的輸出
    private var pendingOutputs: [String] = []

    /// 訂閱中的回呼，依通知種類與訂閱編號
    private var observers: [Channel: [Int: @MainActor () -> Void]] = [:]

    /// 下一個訂閱的編號
    private var nextObserverID = 0

    // MARK: - Init

    /// 建立空白狀態的替身
    ///
    /// - Parameter expectedObservers: `observed` 要等到的訂閱者數
    init(expectedObservers: Int = 1) {
        self.expectedObservers = expectedObservers
    }
}

// MARK: - Nested Types

extension MockSharedStore {

    /// Kotlin 的狀態物件
    final class Snapshot {

        /// 畫面顯示的文字
        let text: String

        /// 第幾次改變
        let revision: Int

        /// 建立狀態物件
        ///
        /// - Parameters:
        ///   - text: 畫面顯示的文字
        ///   - revision: 第幾次改變
        init(text: String, revision: Int) {
            self.text = text
            self.revision = revision
        }
    }

    /// 對映出的畫面值
    struct ViewState: SharedViewState {

        /// 畫面顯示的文字
        let text: String

        /// 對映來源是第幾次改變，不參與相等比較，用來看出宿主有沒有指派
        let revision: Int

        /// 文字是 `sheet` 時當成正在呈現 sheet
        var isPresentingModal: Bool {
            text == "sheet"
        }

        /// 只比較畫面顯示的文字
        ///
        /// - Parameters:
        ///   - lhs: 左側的值
        ///   - rhs: 右側的值
        /// - Returns: 顯示的文字是否相同
        static func == (lhs: ViewState, rhs: ViewState) -> Bool {
            lhs.text == rhs.text
        }

        /// 文字是空的時輸入欄消失，取消聚焦
        ///
        /// - Parameters:
        ///   - previous: 改變之前的畫面值
        ///   - current: 目前聚焦的輸入欄
        /// - Returns: 應該聚焦的輸入欄
        func resolvedFocus(from previous: ViewState, current: Field?) -> Field? {
            text.isEmpty ? nil : current
        }
    }

    /// 替身畫面的輸入欄
    enum Field {

        /// 文字
        case text

        /// 備註
        case note
    }

    /// 替身接受的意圖
    enum Intent {

        /// 文字改成指定的值
        ///
        /// - Parameter text: 新的文字
        case textChanged(String)

        /// 換成新的狀態物件，畫面顯示的內容不變
        case touched

        /// 發出輸出，但還沒送出通知
        ///
        /// - Parameter outputs: 依序發出的輸出
        case outputsRequested([String])
    }
}

private extension MockSharedStore {

    /// 通知的種類
    enum Channel {

        /// 狀態串流
        case state

        /// 有輸出等待
        case output
    }
}

// MARK: - Computed Properties

extension MockSharedStore {

    /// 接到這個替身的 Store 入口
    var source: SharedStoreSource<ViewState, Intent, String> {
        SharedStoreSource(
            currentState: { self.snapshot },
            makeViewState: { self.makeViewState(from: $0) },
            send: { self.receive($0) },
            takeOutputs: { self.takeOutputs() },
            observeState: { await self.subscribe($0, to: .state) },
            observeOutputs: { await self.subscribe($0, to: .output) },
            close: { self.close() }
        )
    }

    /// 目前訂閱中的回呼數，狀態與輸出合計
    var observerCount: Int {
        observers.values.reduce(0) { $0 + $1.count }
    }
}

// MARK: - Internal Method

extension MockSharedStore {

    /// 模擬副作用改變文字，不送出通知
    ///
    /// - Parameter text: 新的文字
    func changeText(_ text: String) {
        snapshot = Snapshot(text: text, revision: snapshot.revision + 1)
    }

    /// 送達一次狀態串流的通知
    func signalState() {
        notify(.state)
    }

    /// 發出一個輸出並通知訂閱者，關閉後沒有作用
    ///
    /// - Parameter output: 要發出的輸出
    func emit(_ output: String) {
        guard closeCount == 0 else {
            return
        }
        pendingOutputs.append(output)
        notify(.output)
    }
}

// MARK: - Private Method

private extension MockSharedStore {

    /// 對映狀態並記下這次對映
    ///
    /// - Parameter snapshot: 要對映的狀態物件
    /// - Returns: 畫面值
    func makeViewState(from snapshot: Snapshot) -> ViewState {
        mappedTexts.append(snapshot.text)
        return ViewState(text: snapshot.text, revision: snapshot.revision)
    }

    /// 處理意圖，關閉後沒有作用
    ///
    /// - Parameter intent: 收到的意圖
    func receive(_ intent: Intent) {
        guard closeCount == 0 else {
            return
        }
        switch intent {
        case .textChanged(let text):
            changeText(text)

        case .touched:
            changeText(snapshot.text)

        case .outputsRequested(let outputs):
            pendingOutputs.append(contentsOf: outputs)
        }
    }

    /// 取走全部等待中的輸出
    ///
    /// - Returns: 依發出順序的輸出
    func takeOutputs() -> [String] {
        defer { pendingOutputs = [] }
        return pendingOutputs
    }

    /// 記下關閉並丟棄沒有取走的輸出
    func close() {
        closeCount += 1
        pendingOutputs = []
        closed.send()
    }

    /// 保留回呼直到呼叫的 `Task` 取消；新的輸出訂閱者在有輸出等待時立即收到通知
    ///
    /// - Parameters:
    ///   - onChange: 通知時呼叫的回呼
    ///   - channel: 通知的種類
    func subscribe(_ onChange: @escaping @MainActor () -> Void, to channel: Channel) async {
        let id = nextObserverID
        nextObserverID += 1
        observers[channel, default: [:]][id] = onChange
        if channel == .output, !pendingOutputs.isEmpty {
            onChange()
        }
        if observers[.state, default: [:]].count >= expectedObservers,
            observers[.output, default: [:]].count >= expectedObservers {
            observed.send()
        }
        // 和 Kotlin 的串流一樣不會自己結束，只在呼叫的 Task 取消時離開
        let neverEnding = AsyncStream<Never> { _ in }
        for await _ in neverEnding {}
        observers[channel]?[id] = nil
    }

    /// 呼叫指定種類的全部回呼
    ///
    /// - Parameter channel: 通知的種類
    func notify(_ channel: Channel) {
        for onChange in Array(observers[channel, default: [:]].values) {
            onChange()
        }
    }
}
