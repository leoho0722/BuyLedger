//
//  SharedStoreList.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 依畫面順序排列的所有共用 Store，只比較識別值
///
/// 父層以它比對同一次更新前後的兩份清單，找出被移除的 Store
struct SharedStoreList<Event: SendableMetatype> {

    // MARK: - Properties

    /// 依畫面順序的項目
    let entries: [SharedStoreEntry<Event>]

    // MARK: - Init

    /// 建立清單
    ///
    /// - Parameter entries: 依畫面順序的項目
    init(_ entries: [SharedStoreEntry<Event>]) {
        self.entries = entries
    }
}

// MARK: - Computed Properties

extension SharedStoreList {

    /// 是否有任何一個 Store 的畫面正在呈現 sheet、alert 或確認對話框
    @MainActor
    var isPresentingModal: Bool {
        entries.contains { $0.isPresentingModal() }
    }
}

// MARK: - Internal Method

extension SharedStoreList {

    /// 找出這一刻有、`current` 已經沒有的項目
    ///
    /// - Parameter current: 更新後的清單
    /// - Returns: 被移除的項目，依畫面順序
    func removed(comparedTo current: Self) -> [SharedStoreEntry<Event>] {
        let remaining = Set(current.entries.map(\.id))
        return entries.filter { !remaining.contains($0.id) }
    }

    /// 收尾這一刻有、`current` 已經沒有的 Store：取走剩下的輸出、關閉，再依序處理取走的輸出
    ///
    /// 全部關閉之後才處理輸出，處理時又改變導覽也不會遇到還開著的已移除 Store
    ///
    /// - Parameters:
    ///   - current: 更新後的清單
    ///   - onEvent: 處理一個輸出轉成的事件，和畫面取走輸出時用同一個函式
    @MainActor
    func finishRemoved(comparedTo current: Self, onEvent: @MainActor (_ event: Event) -> Void) {
        let removed = removed(comparedTo: current)
        for entry in removed {
            // 畫面可能還沒消失，先停止它取走輸出
            entry.detach()
        }
        let events = removed.flatMap { $0.finish() }
        for event in events {
            onEvent(event)
        }
    }
}

// MARK: - Equatable

extension SharedStoreList: Equatable {

    /// 識別值與順序都相同才相等
    ///
    /// - Parameters:
    ///   - lhs: 左側的清單
    ///   - rhs: 右側的清單
    /// - Returns: 兩份清單是否列出同樣的 Store
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.entries.map(\.id) == rhs.entries.map(\.id)
    }
}
