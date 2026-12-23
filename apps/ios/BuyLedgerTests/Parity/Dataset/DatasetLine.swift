//
//  DatasetLine.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

@testable import BuyLedger

/// 資料集的一行，也就是一筆紀錄
struct DatasetLine {

    // MARK: - Properties

    /// 紀錄種類
    let entity: DatasetEntity

    /// 訂單與開團是編號，主檔是名稱，行事曆提醒是 `<開團編號>/<事件識別碼>`
    let key: String

    /// 依固定順序的欄位
    let fields: KeyValuePairs<String, DatasetValue>
}

// MARK: - Init

/// 每一種 SwiftData 紀錄寫進資料集的欄位
///
/// - Note: 欄位的名稱、順序與值的寫法由 `shared/fixtures/dataset/` 的對照檔鎖定，兩個平台要一起改
/// - Note: 寫在 extension 才能保留合成的 memberwise init
extension DatasetLine {

    /// 商品類別的一行
    ///
    /// - Parameter record: 商品類別
    init(_ record: CategoryRecord) {
        self.init(
            entity: .category,
            key: record.name,
            fields: [
                "name": .string(record.name),
            ]
        )
    }

    /// 付款方式的一行
    ///
    /// - Parameter record: 付款方式
    init(_ record: PaymentMethodRecord) {
        self.init(
            entity: .paymentMethod,
            key: record.name,
            fields: [
                "name": .string(record.name),
                "isCardless": .bool(record.isCardless),
                "isBankTransfer": .bool(record.isBankTransfer),
            ]
        )
    }

    /// 訂單來源的一行
    ///
    /// - Parameter record: 訂單來源
    init(_ record: OrderSourceRecord) {
        self.init(
            entity: .orderSource,
            key: record.name,
            fields: [
                "name": .string(record.name),
                "fees": .list(record.fees.map { DatasetValue($0) }),
                "acceptedPaymentMethods": .list(
                    record.acceptedPaymentMethods.map { DatasetValue($0) }
                ),
            ]
        )
    }

    /// 對帳狀態的一行
    ///
    /// - Parameter record: 對帳狀態
    init(_ record: ReconciliationStatusRecord) {
        self.init(
            entity: .reconciliationStatus,
            key: record.name,
            fields: [
                "name": .string(record.name),
            ]
        )
    }

    /// 費用項目的一行
    ///
    /// - Parameter record: 費用項目
    init(_ record: FeeItemRecord) {
        self.init(
            entity: .feeItem,
            key: record.name,
            fields: [
                "name": .string(record.name),
                "calculation": .string(record.calculation),
                "rateBase": .string(record.rateBase),
                "rounding": .string(record.rounding),
                "defaultValue": .decimal(record.defaultValue),
                "appliesToNewOrders": .bool(record.appliesToNewOrders),
            ]
        )
    }

    /// 開團的一行
    ///
    /// - Parameter record: 開團
    init(_ record: CampaignRecord) {
        self.init(
            entity: .campaign,
            key: record.id,
            fields: [
                "id": .string(record.id),
                "name": .string(record.name),
                "openDate": .instant(record.openDate),
                "closeDate": .instant(record.closeDate),
                "status": .string(record.statusRaw),
                "settledDate": .instant(record.settledDate),
                "notes": .string(record.notes),
            ]
        )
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
        self.init(
            entity: .order,
            key: record.id,
            fields: [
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
            ]
        )
    }
}

// MARK: - Computed Properties

extension DatasetLine {

    /// 這一行的 JSON，不含換行
    var text: String {
        DatasetValue.fields(fields).json
    }
}
