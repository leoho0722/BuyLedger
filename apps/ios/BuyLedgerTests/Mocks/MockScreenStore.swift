//
//  MockScreenStore.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

@testable import BuyLedger

/// 一個畫面的共用 Store 替身：顯示測試指定的內容，記下意圖與關閉，並交出測試安排的輸出
///
/// 持有 handle 讓 `isolated deinit` 不會發生，關閉次數只反映明確的關閉
@MainActor
final class MockScreenStore<ViewState, Intent, Output> where ViewState: SharedViewState, Intent: SendableMetatype, Output: SendableMetatype {

    // MARK: - Properties

    /// 接到這個替身的 handle，交給受測的 Coordinator
    private(set) lazy var handle = makeHandle()

    /// 依收到順序的意圖
    private(set) var intents: [Intent] = []

    /// 關閉的次數
    private(set) var closeCount = 0

    /// 每次收到意圖時換成的內容；`nil` 時不改變
    var viewStateOnIntent: ViewState?

    /// 每次收到意圖時依序發出的輸出
    var outputsOnIntent: [Output] = []

    /// 狀態與輸出都有訂閱者時送出
    let observed = Signal()

    /// 關閉時送出
    let closed = Signal()

    /// 目前顯示的內容
    private var viewState: ViewState

    /// 代表目前狀態的物件；宿主以物件辨認狀態有沒有改變，每次改變都換新
    private var state = NSObject()

    /// 等待取走的輸出
    private var pendingOutputs: [Output] = []

    /// 訂閱中的狀態通知
    private var stateObserver: (@MainActor () -> Void)?

    /// 訂閱中的輸出通知
    private var outputObserver: (@MainActor () -> Void)?

    // MARK: - Init

    /// 建立顯示指定內容的替身
    ///
    /// - Parameter viewState: 一開始顯示的內容
    init(viewState: ViewState) {
        self.viewState = viewState
    }
}

// MARK: - Nested Types

extension MockScreenStore {

    /// 這個畫面的 handle 型別
    typealias Handle = SharedStoreHandle<ViewState, Intent, Output>
}

// MARK: - Internal Method

extension MockScreenStore {

    /// 收到的意圖是不是正好是這些；共用模組的意圖以內容比較
    ///
    /// - Parameter expected: 預期依序收到的意圖
    /// - Returns: 種類、內容與順序是否都相同
    func hasReceived(_ expected: [Intent]) -> Bool {
        intents.count == expected.count
            && zip(intents, expected).allSatisfy { intent, expectedIntent in
                (intent as? NSObject)?.isEqual(expectedIntent) == true
            }
    }

    /// 換成新的內容並通知訂閱者，和共用 Store 自己改變狀態時相同
    ///
    /// - Parameter viewState: 新的內容
    func show(_ viewState: ViewState) {
        self.viewState = viewState
        state = NSObject()
        stateObserver?()
    }

    /// 發出輸出並通知訂閱者；沒有訂閱者時留著，等下一次取走
    ///
    /// - Parameter outputs: 依序發出的輸出
    func emit(_ outputs: Output...) {
        pendingOutputs += outputs
        outputObserver?()
    }
}

// MARK: - Private Method

private extension MockScreenStore {

    /// 建立接到這個替身的 handle
    ///
    /// - Returns: 新的 handle
    func makeHandle() -> Handle {
        let initial = (state: state, viewState: viewState)
        return Handle(
            source: SharedStoreSource(
                currentState: { [weak self] in self?.state ?? initial.state },
                makeViewState: { [weak self] _ in self?.viewState ?? initial.viewState },
                send: { [weak self] in self?.receive($0) },
                takeOutputs: { [weak self] in self?.takeOutputs() ?? [] },
                observeState: { [weak self] in await self?.observeState($0) },
                observeOutputs: { [weak self] in await self?.observeOutputs($0) },
                close: { [weak self] in self?.receiveClose() }
            )
        )
    }

    /// 記下意圖，再依測試的安排改變內容與發出輸出；關閉後沒有作用
    ///
    /// - Parameter intent: 收到的意圖
    func receive(_ intent: Intent) {
        guard closeCount == 0 else {
            return
        }
        intents.append(intent)
        if let viewStateOnIntent {
            viewState = viewStateOnIntent
            state = NSObject()
        }
        pendingOutputs += outputsOnIntent
    }

    /// 記下關閉並通知等待的測試
    func receiveClose() {
        closeCount += 1
        closed.send()
    }

    /// 取走全部等待中的輸出
    ///
    /// - Returns: 依發出順序的輸出
    func takeOutputs() -> [Output] {
        defer { pendingOutputs = [] }
        return pendingOutputs
    }

    /// 保留狀態的通知，直到呼叫的工作被取消
    ///
    /// - Parameter onChange: 狀態改變時呼叫
    func observeState(_ onChange: @escaping @MainActor () -> Void) async {
        stateObserver = onChange
        signalIfObserved()
        await Signal().wait()
        stateObserver = nil
    }

    /// 保留輸出的通知，直到呼叫的工作被取消；已經有輸出等待時立即通知一次
    ///
    /// - Parameter onChange: 有輸出等待時呼叫
    func observeOutputs(_ onChange: @escaping @MainActor () -> Void) async {
        outputObserver = onChange
        if !pendingOutputs.isEmpty {
            onChange()
        }
        signalIfObserved()
        await Signal().wait()
        outputObserver = nil
    }

    /// 狀態與輸出都在訂閱時送出 `observed`
    func signalIfObserved() {
        guard stateObserver != nil, outputObserver != nil else {
            return
        }
        observed.send()
    }
}
