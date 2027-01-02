//
//  LegacyOrder.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

/// 讀出的一筆訂單，照片只保留雜湊
struct LegacyOrder: Equatable, Sendable {

    // MARK: - Properties

    /// 訂單編號
    var id: String

    /// 客戶資料
    var customer: LedgerCustomer

    /// 訂單狀態
    var status: OrderStatus

    /// 商品原始幣別代碼
    var currency: String

    /// 訂單日期
    var date: Date

    /// 商品項目
    var items: [LedgerOrderItem]

    /// 商品折合 TWD 後的成本
    var itemCost: Decimal

    /// 國內運費成本
    var domesticShipping: Decimal

    /// 國際運費成本
    var internationalShipping: Decimal

    /// 商品來源國的國內運費成本
    var foreignDomesticShipping: Decimal

    /// 向客戶收款的金額
    var chargedAmount: Decimal

    /// 無卡付款的折抵金額
    var cardlessDeductionAmount: Decimal

    /// 無卡付款的補款金額
    var cardlessSupplementAmount: Decimal

    /// 訂單來源
    var orderSource: String

    /// 商品類別
    var categories: [String]

    /// 付款方式
    var paymentMethod: String

    /// 訂單備註
    var notes: String

    /// 對帳狀態
    var reconciliationStatus: String

    /// 所屬開團名稱
    var campaignNames: [String]

    /// 收款狀態的原始字串
    var paymentReceiptStatus: String

    /// 每張照片的 SHA-256，小寫十六進位，依照片順序
    var photoHashes: [String]

    /// 合併來源訂單編號
    var mergedSourceIDs: [String]

    /// 費用快照
    var feeEntries: [PersistedFeeEntry]
}

// MARK: - Init

extension LegacyOrder {

    /// 由紀錄轉換，不讀照片，`photoHashes` 是空的；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter record: 訂單紀錄
    init(_ record: OrderRecord) {
        id = record.id
        customer = record.customer
        status = record.status
        currency = record.currency
        date = record.date
        items = record.items
        itemCost = record.itemCost
        domesticShipping = record.domesticShipping
        internationalShipping = record.internationalShipping
        foreignDomesticShipping = record.foreignDomesticShipping
        chargedAmount = record.chargedAmount
        cardlessDeductionAmount = record.cardlessDeductionAmount
        cardlessSupplementAmount = record.cardlessSupplementAmount
        orderSource = record.orderSource
        categories = record.categories
        paymentMethod = record.paymentMethod
        notes = record.notes
        reconciliationStatus = record.reconciliationStatus
        campaignNames = record.campaignNames
        paymentReceiptStatus = record.paymentReceiptStatus
        photoHashes = []
        mergedSourceIDs = record.mergedSourceIDs
        feeEntries = record.feeEntries
    }
}
