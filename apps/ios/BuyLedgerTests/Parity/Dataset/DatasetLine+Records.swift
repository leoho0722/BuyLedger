//
//  DatasetLine+Records.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

@testable import BuyLedger

// MARK: - Init

/// 每一種 SwiftData 紀錄寫進資料集的欄位
///
/// - Note: 欄位的名稱、順序與值的寫法由 `shared/fixtures/dataset/` 的對照檔鎖定，兩個平台要一起改
extension DatasetLine {

    /// 商品類別的一行
    ///
    /// - Parameter record: 商品類別
    init(_ record: CategoryRecord) {
        self.init(entity: .category, key: record.name, fields: [
            "name": .string(record.name),
        ])
    }

    /// 付款方式的一行
    ///
    /// - Parameter record: 付款方式
    init(_ record: PaymentMethodRecord) {
        self.init(entity: .paymentMethod, key: record.name, fields: [
            "name": .string(record.name),
            "isCardless": .bool(record.isCardless),
            "isBankTransfer": .bool(record.isBankTransfer),
        ])
    }

    /// 訂單來源的一行
    ///
    /// - Parameter record: 訂單來源
    init(_ record: OrderSourceRecord) {
        self.init(entity: .orderSource, key: record.name, fields: [
            "name": .string(record.name),
            "fees": .list(record.fees.map { DatasetValue($0) }),
            "acceptedPaymentMethods": .list(
                record.acceptedPaymentMethods.map { DatasetValue($0) }
            ),
        ])
    }

    /// 對帳狀態的一行
    ///
    /// - Parameter record: 對帳狀態
    init(_ record: ReconciliationStatusRecord) {
        self.init(entity: .reconciliationStatus, key: record.name, fields: [
            "name": .string(record.name),
        ])
    }

    /// 費用項目的一行
    ///
    /// - Parameter record: 費用項目
    init(_ record: FeeItemRecord) {
        self.init(entity: .feeItem, key: record.name, fields: [
            "name": .string(record.name),
            "calculation": .string(record.calculation),
            "rateBase": .string(record.rateBase),
            "rounding": .string(record.rounding),
            "defaultValue": .decimal(record.defaultValue),
            "appliesToNewOrders": .bool(record.appliesToNewOrders),
        ])
    }

    /// 開團的一行
    ///
    /// - Parameter record: 開團
    init(_ record: CampaignRecord) {
        self.init(entity: .campaign, key: record.id, fields: [
            "id": .string(record.id),
            "name": .string(record.name),
            "openDate": .instant(record.openDate),
            "closeDate": .instant(record.closeDate),
            "status": .string(record.statusRaw),
            "settledDate": .instant(record.settledDate),
            "notes": .string(record.notes),
        ])
    }

    /// 行事曆提醒的一行
    ///
    /// - Parameter record: 行事曆提醒
    init(_ record: CampaignReminderRecord) {
        self.init(
            entity: .campaignReminderLink,
            key: "\(record.campaignID)/\(record.eventIdentifier)",
            fields: [
                "campaignId": .string(record.campaignID),
                "eventIdentifier": .string(record.eventIdentifier),
                "reminderTimestamp": .instant(record.reminderTimestamp),
            ]
        )
    }

    /// 訂單的一行
    ///
    /// - Parameter record: 訂單
    init(_ record: OrderRecord) {
        self.init(entity: .order, key: record.id, fields: [
            "id": .string(record.id),
            "customerName": .string(record.customer.name),
            "customerInitials": .string(record.customer.initials),
            "customerTier": .string(record.customer.tier.rawValue),
            "status": .string(record.status.rawValue),
            "currency": .string(record.currency),
            "date": .instant(record.date),
            "items": .list(record.items.map { DatasetValue($0) }),
            "itemCost": .decimal(record.itemCost),
            "domesticShipping": .decimal(record.domesticShipping),
            "internationalShipping": .decimal(record.internationalShipping),
            "foreignDomesticShipping": .decimal(record.foreignDomesticShipping),
            "chargedAmount": .decimal(record.chargedAmount),
            "cardlessDeductionAmount": .decimal(record.cardlessDeductionAmount),
            "cardlessSupplementAmount": .decimal(record.cardlessSupplementAmount),
            "orderSource": .string(record.orderSource),
            "categories": .strings(record.categories),
            "paymentMethod": .string(record.paymentMethod),
            "notes": .string(record.notes),
            "reconciliationStatus": .string(record.reconciliationStatus),
            "campaignNames": .strings(record.campaignNames),
            "paymentReceiptStatus": .string(record.paymentReceiptStatus),
            "photos": .strings(record.photos.map(\.sha256)),
            "mergedSourceIds": .strings(record.mergedSourceIDs),
            "feeEntries": .list(record.feeEntries.map { DatasetValue($0) }),
        ])
    }
}

// MARK: - Private Method

private extension DatasetValue {

    /// 訂單的一個商品；不含識別碼，因為 SwiftData 沒有保存它，每次讀出都不同
    ///
    /// - Parameter item: 商品
    init(_ item: LedgerOrderItem) {
        self = .fields([
            "name": .string(item.name),
            "quantity": .integer(Int64(item.quantity)),
            "unitPrice": .decimal(item.unitPrice),
        ])
    }

    /// 訂單的一筆費用
    ///
    /// - Parameter entry: 費用
    init(_ entry: PersistedFeeEntry) {
        self = .fields([
            "name": .string(entry.name),
            "calculation": .string(entry.calculation),
            "rateBase": .string(entry.rateBase),
            "rounding": .string(entry.rounding),
            "value": .decimal(entry.value),
            "origin": .string(entry.origin),
        ])
    }

    /// 訂單來源或付款方式組合的一筆費用
    ///
    /// - Parameter fee: 費用
    init(_ fee: PersistedFeeItemValue) {
        self = .fields([
            "feeItemName": .string(fee.feeItemName),
            "value": .decimal(fee.value),
        ])
    }

    /// 訂單來源接受的一個付款方式
    ///
    /// - Parameter method: 付款方式與它的費用
    init(_ method: PersistedAcceptedPaymentMethod) {
        self = .fields([
            "paymentMethodName": .string(method.paymentMethodName),
            "fees": .list(method.fees.map { DatasetValue($0) }),
        ])
    }
}
