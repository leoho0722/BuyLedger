//
//  ParityPaymentMethod.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

@testable import BuyLedger

/// 對照檔內的付款方式
struct ParityPaymentMethod: Codable, Sendable {

    // MARK: - Properties

    /// 付款方式名稱
    var name: String

    /// 是否屬於無卡付款
    var isCardless = false

    /// 是否屬於銀行匯款
    var isBankTransfer = false
}

// MARK: - Init

extension ParityPaymentMethod {

    /// 由 App 的付款方式轉換，寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter info: 付款方式
    init(_ info: PaymentMethodInfo) {
        self.init(name: info.name, isCardless: info.isCardless, isBankTransfer: info.isBankTransfer)
    }
}

// MARK: - Computed Properties

extension ParityPaymentMethod {

    /// 資料庫內的紀錄
    var record: PaymentMethodRecord {
        PaymentMethodRecord(name: name, isCardless: isCardless, isBankTransfer: isBankTransfer)
    }
}
