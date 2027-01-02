//
//  OrderFormSeed.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import KotlinRuntime

/// 開啟訂單表單的方式：新增、編輯一筆訂單，或確認兩筆訂單合併後的內容
///
/// 直接保存共用模組的值，建立表單的 Store 時原樣交回，不另外對映一份
struct OrderFormSeed: Sendable {

    // MARK: - Properties

    /// 共用模組的值，內容不會改變
    private let reference: KotlinReference<any SharedPresentation.orderedit.OrderEditSeed>

    // MARK: - Init

    /// 由共用模組的值建立
    ///
    /// - Parameter shared: 共用模組的開啟方式
    init(_ shared: any SharedPresentation.orderedit.OrderEditSeed) {
        reference = KotlinReference(shared)
    }
}

// MARK: - Computed Properties

extension OrderFormSeed {

    /// 建立表單的 Store 時交給共用模組的值
    var shared: any SharedPresentation.orderedit.OrderEditSeed {
        reference.object
    }

    /// 正在編輯的訂單編號；新增與合併確認沒有
    var editedOrderID: String? {
        switch shared.sealedType() {
        case .existing(let existing):
            existing.value.orderId

        case .merge, .new, .restored:
            nil
        }
    }
}

// MARK: - Equatable

extension OrderFormSeed: Equatable {

    /// 以共用模組的內容比較
    ///
    /// - Parameters:
    ///   - lhs: 左側的開啟方式
    ///   - rhs: 右側的開啟方式
    /// - Returns: 兩者的種類與內容是否相同
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.shared.isEqual(rhs.shared)
    }
}
