//
//  SyntheticOrderListEvent.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared

#if DEBUG

/// 合成訂單清單交給父層的事件
enum SyntheticOrderListEvent: Equatable, Sendable {

    /// 已經儲存
    ///
    /// - Parameter note: 去掉頭尾空白的自由文字
    case saved(note: String)
}

// MARK: - Init

extension SyntheticOrderListEvent {

    /// 由共用模組的輸出建立
    ///
    /// - Parameter output: 共用模組的輸出
    init(_ output: any SyntheticOrderListOutput) {
        switch output.sealedType() {
        case .saved(let saved):
            self = .saved(note: saved.value.note)
        }
    }
}

#endif
