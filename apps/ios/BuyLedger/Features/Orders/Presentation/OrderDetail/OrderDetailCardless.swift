//
//  OrderDetailCardless.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單詳情的無卡折抵與補款，金額的單位是新台幣
struct OrderDetailCardless: Equatable, Sendable {

    // MARK: - Properties

    /// 折抵金額，共用模組交出的字串讀不懂時為 `nil`
    let deductionAmount: Decimal?

    /// 補款金額，共用模組交出的字串讀不懂時為 `nil`
    let supplementAmount: Decimal?
}

// MARK: - Init

extension OrderDetailCardless {

    /// 由共用模組的無卡明細建立
    ///
    /// - Parameters:
    ///   - cardless: 共用模組的無卡明細
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ cardless: SharedPresentation.orderdetail.OrderDetailCardless,
        reader: SharedFieldReader
    ) {
        self.init(
            deductionAmount: reader.decimal(
                cardless.deductionAmount,
                field: "cardless.deductionAmount"
            ),
            supplementAmount: reader.decimal(
                cardless.supplementAmount,
                field: "cardless.supplementAmount"
            )
        )
    }
}
