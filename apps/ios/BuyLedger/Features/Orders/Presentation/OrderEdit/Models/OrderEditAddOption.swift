//
//  OrderEditAddOption.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 在訂單表單新增中的主檔選項；輸入的名稱留在選擇器，送出後才交給共用模組
struct OrderEditAddOption: Equatable, Sendable {

    // MARK: - Properties

    /// 主檔種類
    let kind: OrderEditOptionKind

    /// 是否沒有新增成功
    let hasFailed: Bool
}

// MARK: - Init

extension OrderEditAddOption {

    /// 由共用模組的新增表單建立
    ///
    /// - Parameter addOption: 共用模組的新增表單
    init(_ addOption: SharedPresentation.orderedit.OrderEditAddOption) {
        self.init(
            kind: OrderEditOptionKind(addOption.kind),
            hasFailed: addOption.form.problem != nil
        )
    }
}
