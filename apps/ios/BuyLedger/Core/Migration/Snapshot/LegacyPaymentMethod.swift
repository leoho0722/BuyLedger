//
//  LegacyPaymentMethod.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

/// 讀出的一筆付款方式
struct LegacyPaymentMethod: Equatable, Sendable {

    // MARK: - Properties

    /// 付款方式名稱
    var name: String

    /// 是否屬於無卡類付款方式
    var isCardless: Bool

    /// 是否屬於銀行匯款類付款方式
    var isBankTransfer: Bool
}

// MARK: - Init

extension LegacyPaymentMethod {

    /// 由紀錄轉換，寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter record: 付款方式紀錄
    init(_ record: PaymentMethodRecord) {
        name = record.name
        isCardless = record.isCardless
        isBankTransfer = record.isBankTransfer
    }

    /// 由 App 使用的付款方式轉換，內容和存成紀錄後再讀出相同
    ///
    /// - Parameter method: 付款方式
    init(_ method: PaymentMethodInfo) {
        name = method.name
        isCardless = method.isCardless
        isBankTransfer = method.isBankTransfer
    }
}
