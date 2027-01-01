//
//  PaymentMethodFlags.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/8/23.
//

import Foundation

/// 付款方式的分類旗標集合
struct PaymentMethodFlags: Codable, Equatable, Hashable, Sendable {

    // MARK: - Properties

    /// 是否屬於無卡類付款方式
    let isCardless: Bool

    /// 是否屬於銀行匯款類付款方式
    let isBankTransfer: Bool
}

// MARK: - Init

extension PaymentMethodFlags {

    /// 建立兩個分類旗標都關閉的預設值
    init() {
        self.init(isCardless: false, isBankTransfer: false)
    }
}

// MARK: - Internal Method

extension PaymentMethodFlags {

    /// 逐旗標取聯集，任一邊開啟的旗標在結果中維持開啟
    ///
    /// - Parameter other: 要合併進來的另一組旗標
    /// - Returns: 合併後的旗標
    func merging(_ other: PaymentMethodFlags) -> PaymentMethodFlags {
        PaymentMethodFlags(
            isCardless: isCardless || other.isCardless,
            isBankTransfer: isBankTransfer || other.isBankTransfer
        )
    }
}
