//
//  ParityOrder.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Dependencies
import Foundation

@testable import BuyLedger

/// 對照檔內的訂單，欄位名與 `LedgerOrder` 相同，日期為毫秒
///
/// - Note: 商品項目的識別碼不影響公式，不寫進對照檔，還原時依位置給固定值
struct ParityOrder: Codable, Sendable {

    // MARK: - Properties

    /// 訂單編號
    var id: String

    /// 客戶資料
    var customer = Customer()

    /// 訂單狀態
    var status = OrderStatus.confirmed

    /// 商品幣別
    var currency = "TWD"

    /// 訂單日期
    var dateEpochMillis: EpochMilliseconds = "2026-04-15T12:00:00.000+08:00"

    /// 商品項目
    var items: [Item] = []

    /// 商品成本
    var itemCost: CanonicalDecimal = 0

    /// 國內運費成本
    var domesticShipping: CanonicalDecimal = 0

    /// 國際運費成本
    var internationalShipping: CanonicalDecimal = 0

    /// 商品來源國的國內運費成本
    var foreignDomesticShipping: CanonicalDecimal = 0

    /// 向客戶收取的金額
    var chargedAmount: CanonicalDecimal = 0

    /// 無卡付款的折抵金額
    var cardlessDeductionAmount: CanonicalDecimal = 0

    /// 無卡付款的補款金額
    var cardlessSupplementAmount: CanonicalDecimal = 0

    /// 訂單來源
    var orderSource = "Shop"

    /// 商品類別
    var categories: [String] = []

    /// 付款方式
    var paymentMethod = "Cash"

    /// 訂單備註
    var notes = ""

    /// 對帳狀態
    var reconciliationStatus = ""

    /// 所屬開團名稱
    var campaignNames: [String] = []

    /// 收款狀態
    var paymentReceiptStatus = PaymentReceiptStatus.pending

    /// 訂單照片，以 Base64 字串寫出
    var photos: [Data] = []

    /// 合併前的訂單編號
    var mergedSourceIDs: [String] = []

    /// 費用清單
    var feeEntries: [ParityFeeEntry] = []
}

// MARK: - Init

extension ParityOrder {

    /// 由公式使用的訂單轉換，寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter order: 要寫進對照檔的訂單
    init(_ order: LedgerOrder) {
        self.init(
            id: order.id,
            customer: Customer(
                name: order.customer.name,
                initials: order.customer.initials,
                tier: order.customer.tier
            ),
            status: order.status,
            currency: order.currency.rawValue,
            dateEpochMillis: EpochMilliseconds(order.date),
            items: order.items.map {
                Item(
                    name: $0.name,
                    quantity: $0.quantity,
                    unitPrice: CanonicalDecimal($0.unitPrice)
                )
            },
            itemCost: CanonicalDecimal(order.itemCost),
            domesticShipping: CanonicalDecimal(order.domesticShipping),
            internationalShipping: CanonicalDecimal(order.internationalShipping),
            foreignDomesticShipping: CanonicalDecimal(order.foreignDomesticShipping),
            chargedAmount: CanonicalDecimal(order.chargedAmount),
            cardlessDeductionAmount: CanonicalDecimal(order.cardlessDeductionAmount),
            cardlessSupplementAmount: CanonicalDecimal(order.cardlessSupplementAmount),
            orderSource: order.orderSource,
            categories: order.categories,
            paymentMethod: order.paymentMethod,
            notes: order.notes,
            reconciliationStatus: order.reconciliationStatus,
            campaignNames: order.campaignNames,
            paymentReceiptStatus: order.paymentReceiptStatus,
            photos: order.photos,
            mergedSourceIDs: order.mergedSourceIDs,
            feeEntries: order.feeEntries.map(ParityFeeEntry.init)
        )
    }
}

// MARK: - Nested Types

extension ParityOrder {

    /// 對照檔內的客戶
    struct Customer: Codable, Sendable {

        /// 客戶姓名
        var name = "Amy"

        /// 姓名縮寫
        var initials = "AM"

        /// 客戶分級
        var tier = CustomerTier.regular
    }

    /// 對照檔內的商品項目
    struct Item: Codable, Sendable {

        /// 商品名稱
        var name = "Item"

        /// 數量
        var quantity = 1

        /// 單價
        var unitPrice: CanonicalDecimal = 0
    }
}

// MARK: - Computed Properties

extension ParityOrder {

    /// 還原成公式使用的訂單
    var ledgerOrder: LedgerOrder {
        LedgerOrder(
            id: id,
            customer: LedgerCustomer(
                name: customer.name,
                initials: customer.initials,
                tier: customer.tier
            ),
            status: status,
            currency: CurrencyCode(rawValue: currency),
            date: dateEpochMillis.date,
            items: items.enumerated().map { index, item in
                LedgerOrderItem(
                    id: UUID(index),
                    name: item.name,
                    quantity: item.quantity,
                    unitPrice: item.unitPrice.value
                )
            },
            itemCost: itemCost.value,
            domesticShipping: domesticShipping.value,
            internationalShipping: internationalShipping.value,
            foreignDomesticShipping: foreignDomesticShipping.value,
            chargedAmount: chargedAmount.value,
            cardlessDeductionAmount: cardlessDeductionAmount.value,
            cardlessSupplementAmount: cardlessSupplementAmount.value,
            orderSource: orderSource,
            categories: categories,
            paymentMethod: paymentMethod,
            notes: notes,
            reconciliationStatus: reconciliationStatus,
            campaignNames: campaignNames,
            paymentReceiptStatus: paymentReceiptStatus,
            photos: photos,
            mergedSourceIDs: mergedSourceIDs,
            feeEntries: feeEntries.map(\.orderFeeEntry)
        )
    }
}
