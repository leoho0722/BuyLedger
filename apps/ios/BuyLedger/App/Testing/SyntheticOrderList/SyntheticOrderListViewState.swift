//
//  SyntheticOrderListViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import Foundation

#if DEBUG

/// 合成訂單清單顯示的值
struct SyntheticOrderListViewState: SharedViewState, Sendable {

    // MARK: - Properties

    /// 搜尋文字；宣告在第一個，每次按鍵都不同，比較相等時不必比到清單
    let searchText: String

    /// 共用模組建立過幾次列；0 代表清單還沒有就緒
    let generation: Int

    /// 自由文字欄的內容
    let note: String

    /// 金額欄的內容；格式錯誤時為 `nil`
    let amount: Decimal?

    /// 符合搜尋文字的列，依日期分組
    let sections: [SyntheticOrderSectionValue]
}

// MARK: - Init

extension SyntheticOrderListViewState {

    /// 由共用模組的狀態建立，區段由呼叫端對映
    ///
    /// - Parameters:
    ///   - state: 共用模組的狀態
    ///   - amount: 已經換算的金額欄內容
    ///   - sections: 已經對映的區段
    init(
        state: SyntheticOrderListState,
        amount: Decimal?,
        sections: [SyntheticOrderSectionValue]
    ) {
        self.init(
            searchText: state.searchText,
            generation: Int(state.generation),
            note: state.note,
            amount: amount,
            sections: sections
        )
    }
}

// MARK: - Computed Properties

extension SyntheticOrderListViewState {

    /// 合成訂單清單沒有 sheet 與 alert
    var isPresentingModal: Bool {
        false
    }

    /// 是否可以儲存；金額格式錯誤時不行，避免以其他數值蓋掉原本的內容
    var canSave: Bool {
        amount != nil
    }

    /// 符合搜尋文字的筆數
    var rowCount: Int {
        sections.reduce(0) { $0 + $1.rows.count }
    }
}

#endif
