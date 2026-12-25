//
//  SharedStoreList.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 依畫面順序排列的所有共用 Store，只比較識別值
///
/// 父層以它比對同一次更新前後的 state，找出被移除的 Store
struct SharedStoreList<Action: SendableMetatype> {

    // MARK: - Properties

    /// 依畫面順序的項目
    let entries: [SharedStoreEntry<Action>]

    // MARK: - Init

    /// 建立清單
    ///
    /// - Parameter entries: 依畫面順序的項目
    init(_ entries: [SharedStoreEntry<Action>]) {
        self.entries = entries
    }
}

// MARK: - Computed Properties

extension SharedStoreList {

    /// 是否有任何一個 Store 的畫面正在呈現 sheet、alert 或確認對話框
    @MainActor var isPresentingModal: Bool {
        entries.contains { $0.isPresentingModal() }
    }
}

// MARK: - Internal Method

extension SharedStoreList {

    /// 找出這一刻有、`current` 已經沒有的項目
    ///
    /// - Parameter current: 更新後的清單
    /// - Returns: 被移除的項目，依畫面順序
    func removed(comparedTo current: Self) -> [SharedStoreEntry<Action>] {
        let remaining = Set(current.entries.map(\.id))
        return entries.filter { !remaining.contains($0.id) }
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
