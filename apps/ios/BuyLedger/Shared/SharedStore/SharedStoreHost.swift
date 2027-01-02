//
//  SharedStoreHost.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Observation
import SwiftUI

/// 一個共用 Store 在 Swift 端的宿主，把 Kotlin 狀態對映成畫面的值
@Observable
@MainActor
final class SharedStoreHost<ViewState, Intent, Output> where ViewState: SharedViewState, Intent: SendableMetatype, Output: SendableMetatype {

    // MARK: - Properties

    /// 畫面目前顯示的值
    private(set) var viewState: ViewState

    /// 目前聚焦的輸入欄，和 Store 一樣長壽；畫面的 `@FocusState` 跟隨它
    var focusedField: ViewState.FocusedField?

    /// `viewState` 換成新值之後立刻呼叫，早於畫面更新，參數是改變之前的值；依這個值建立或關閉其他 Store 時使用
    @ObservationIgnored var onViewStateChange: (@MainActor (_ previous: ViewState) -> Void)?

    /// 上次對映的 Kotlin 狀態；持有它，同一個 Kotlin 物件才會拿到同一個 Swift 物件
    @ObservationIgnored private var mappedState: AnyObject

    /// Store 是否已經關閉；關閉之後送出的意圖不會執行，畫面關閉後才完成的工作要先確認
    @ObservationIgnored private(set) var isClosed = false

    /// Kotlin Store 的入口
    private let source: SharedStoreSource<ViewState, Intent, Output>

    // MARK: - Init

    /// 建立宿主並對映目前的狀態
    ///
    /// - Parameter source: Kotlin Store 的入口
    init(source: SharedStoreSource<ViewState, Intent, Output>) {
        guard let initial = source.readIfChanged(nil) else {
            preconditionFailure("沒有上次的狀態時，readIfChanged 一定要回傳目前的狀態")
        }
        self.source = source
        mappedState = initial.state
        viewState = initial.viewState
    }
}

// MARK: - Internal Method

extension SharedStoreHost {

    /// 送出意圖，返回前 `viewState` 已是新值
    ///
    /// - Parameter intent: 要送出的意圖
    func send(_ intent: Intent) {
        source.send(intent)
        refresh()
    }

    /// 記為已經關閉，由持有它的 `SharedStoreHandle` 在關閉 Store 時呼叫
    func markClosed() {
        isClosed = true
    }

    /// 建立輸入元件用的綁定，讀的是宿主目前的值，寫入時送出意圖
    ///
    /// - Parameters:
    ///   - read: 從畫面的值取出欄位
    ///   - makeIntent: 把寫入的值包成意圖
    /// - Returns: 寫入後立即讀回新值的綁定
    func binding<Value: Sendable>(
        _ read: @escaping @MainActor (ViewState) -> Value,
        send makeIntent: @escaping @MainActor (Value) -> Intent
    ) -> Binding<Value> {
        Binding(
            get: { read(self.viewState) },
            set: { self.send(makeIntent($0)) }
        )
    }

    /// 訂閱狀態與輸出的通知，直到呼叫的 `Task` 取消
    ///
    /// 不取走輸出：收到通知時由 `onOutputs` 決定如何取走
    ///
    /// - Parameter onOutputs: 有輸出等待時呼叫
    func observe(onOutputs: @escaping @MainActor () -> Void) async {
        let observeState = source.observeState
        let observeOutputs = source.observeOutputs
        async let states: Void = observeState { self.refresh() }
        async let outputs: Void = observeOutputs(onOutputs)
        _ = await (states, outputs)
    }

    /// 取走等待中的輸出，並把 `viewState` 更新到不早於這些輸出的內容
    ///
    /// 狀態與輸出各自通知，輸出可能先到；Store 先更新狀態才發出輸出，所以取走之後再重讀
    ///
    /// - Returns: 尚未取走的輸出，依發出順序
    func takeOutputs() -> [Output] {
        let outputs = source.takeOutputs()
        if !outputs.isEmpty {
            refresh()
        }
        return outputs
    }
}

// MARK: - Private Method

private extension SharedStoreHost {

    /// 唯一的更新入口：讀目前的 Kotlin 狀態，物件沒換就不對映，對映結果相等就不指派
    ///
    /// 狀態串流的元素可能比送出後已對映的狀態舊，所以一律重讀目前的狀態
    func refresh() {
        guard let update = source.readIfChanged(mappedState) else {
            return
        }
        mappedState = update.state
        guard update.viewState != viewState else {
            return
        }
        let previousViewState = viewState
        viewState = update.viewState
        updateFocus(from: previousViewState)
        onViewStateChange?(previousViewState)
    }

    /// 依新的畫面值決定聚焦的輸入欄；在畫面值之後更新，新出現的輸入欄才已經存在
    ///
    /// - Parameter previousViewState: 改變之前的畫面值
    func updateFocus(from previousViewState: ViewState) {
        let field = viewState.resolvedFocus(from: previousViewState, current: focusedField)
        guard field != focusedField else {
            return
        }
        focusedField = field
    }
}
