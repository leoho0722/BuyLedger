//
//  SharedStoreHandle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import OSLog

/// 持有一個共用 Store 唯一的宿主，由導覽元素或 Coordinator 保存；同一個實例才相等
///
/// 元素移除時由父層呼叫 `close()`，不靠 view 或 state 副本的釋放時機
@MainActor
final class SharedStoreHandle<ViewState, Intent, Output> where ViewState: SharedViewState, Intent: SendableMetatype, Output: SendableMetatype {

    // MARK: - Properties

    /// 這個 Store 的宿主，顯示同一個元素的 view 都使用它
    let host: SharedStoreHost<ViewState, Intent, Output>

    /// Store 是否已經關閉
    private(set) var isClosed = false

    /// 父層是否已經移除元素；移除後輸出只由 `close()` 取走
    private var isDetached = false

    /// 已從宿主取走、還沒交出去的輸出
    private var undeliveredOutputs: [Output] = []

    /// 關閉 Kotlin Store
    private let closeStore: @MainActor () -> Void

    // MARK: - Init

    /// 建立 handle 與它的宿主
    ///
    /// - Parameter source: Kotlin Store 的入口
    init(source: SharedStoreSource<ViewState, Intent, Output>) {
        host = SharedStoreHost(source: source)
        closeStore = source.close
    }

    /// 保底：沒有關閉就釋放時在此關閉
    ///
    /// 同一次更新內建立又移除的元素、測試與 Preview 直接釋放 Coordinator 時都會走到這裡，不算錯誤
    isolated deinit {
        guard !isClosed else {
            return
        }
        host.markClosed()
        closeStore()
        AppLogger.sharedStore.notice("共用 Store 沒有關閉就釋放，已在釋放時關閉")
    }
}

// MARK: - Internal Method

extension SharedStoreHandle {

    /// 取走等待中的輸出，依序交給 `onOutput`；父層移除元素之後不再交出，留給 `close()`
    ///
    /// 處理前一個輸出可能就移除了元素，所以每次交出之前都重新確認
    ///
    /// - Parameter onOutput: 處理一個輸出
    func deliverOutputs(to onOutput: @MainActor (Output) -> Void) {
        guard !isDetached else {
            return
        }
        undeliveredOutputs += host.takeOutputs()
        while !isDetached, !undeliveredOutputs.isEmpty {
            onOutput(undeliveredOutputs.removeFirst())
        }
    }

    /// 父層移除元素的當下呼叫；關閉在稍後才執行，這段時間畫面不可再取走輸出
    func detach() {
        isDetached = true
    }

    /// 取完還沒交出去的輸出再關閉 Store
    ///
    /// - Returns: 還沒交出去的輸出，依發出順序；已經關閉時回傳空清單
    func close() -> [Output] {
        guard !isClosed else {
            return []
        }
        isClosed = true
        host.markClosed()
        let outputs = undeliveredOutputs + host.takeOutputs()
        undeliveredOutputs = []
        closeStore()
        return outputs
    }
}

// MARK: - Hashable

extension SharedStoreHandle: nonisolated Hashable {

    /// 同一個實例才相等
    ///
    /// - Parameters:
    ///   - lhs: 左側的 handle
    ///   - rhs: 右側的 handle
    /// - Returns: 兩者是否為同一個實例
    nonisolated static func == (lhs: SharedStoreHandle, rhs: SharedStoreHandle) -> Bool {
        lhs === rhs
    }

    /// 以實例的識別值計算雜湊，導覽路徑的元素才能帶著 handle
    ///
    /// - Parameter hasher: 累計雜湊的計算器
    nonisolated func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }
}

// MARK: - Identifiable

extension SharedStoreHandle: nonisolated Identifiable {}
