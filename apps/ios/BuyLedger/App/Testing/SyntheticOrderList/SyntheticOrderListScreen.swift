//
//  SyntheticOrderListScreen.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import SwiftUI

#if DEBUG

/// 合成訂單清單的整個畫面，把宿主接到只認得值與閉包的內容
struct SyntheticOrderListScreen: View {

    // MARK: - Properties

    /// 最近一次儲存的自由文字；還沒有儲存時為 `nil`
    @State private var savedNote: String?

    /// 要顯示的 Store
    private let handle: SyntheticOrderListHandle

    // MARK: - Init

    /// 建立畫面
    ///
    /// - Parameter handle: 要顯示的 Store
    init(handle: SyntheticOrderListHandle) {
        self.handle = handle
    }

    // MARK: - Body

    /// 訂閱 Store 並顯示清單
    var body: some View {
        SharedStoreContainerView(handle: handle, onOutput: { receive($0) }) { host, send in
            NavigationStack {
                SyntheticOrderListView(
                    viewState: host.viewState,
                    savedNote: savedNote,
                    searchText: host.binding(
                        { $0.searchText },
                        send: { SyntheticOrderListIntent.SearchTextChanged(text: $0) }
                    ),
                    note: host.binding(
                        { $0.note },
                        send: { SyntheticOrderListIntent.NoteChanged(text: $0) }
                    ),
                    amount: amountBinding(host: host),
                    onSave: { send(SyntheticOrderListIntent.SaveRequested.shared) }
                )
            }
        }
    }
}

// MARK: - Internal Method

extension SyntheticOrderListScreen {

    /// 建立金額欄的綁定
    ///
    /// - Parameter host: 目前的宿主
    /// - Returns: 寫入時送出正規化字串的綁定；金額格式錯誤時為 `nil`，不提供編輯
    func amountBinding(
        host: SharedStoreHost<
            SyntheticOrderListViewState,
            any SyntheticOrderListIntent,
            SyntheticOrderListEvent
        >
    ) -> Binding<Decimal>? {
        guard let amount = host.viewState.amount else {
            return nil
        }
        // 輸入欄移除之前格式才變成錯誤時，維持最後讀得懂的金額，不當成 0
        return host.binding(
            { $0.amount ?? amount },
            send: { SyntheticOrderListIntent.AmountChanged(amount: CanonicalDecimal($0).text) }
        )
    }
}

// MARK: - Private Method

private extension SyntheticOrderListScreen {

    /// 處理父層收到的事件
    ///
    /// - Parameter event: 合成訂單清單的事件
    func receive(_ event: SyntheticOrderListEvent) {
        switch event {
        case .saved(let note):
            savedNote = note
        }
    }
}

#endif
