//
//  DatasetLine.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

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

/// 每一種紀錄寫進資料集的欄位
///
/// - Note: 欄位的名稱、順序與值的寫法由 `shared/fixtures/dataset/` 的對照檔鎖定，兩個平台要一起改
/// - Note: 寫在 extension 才能保留合成的 memberwise init
extension DatasetLine {

    /// 商品類別的一行
    ///
    /// - Parameter name: 類別名稱
    init(category name: String) {
        self.init(entity: .category, key: name, fields: ["name": .string(name)])
    }

    /// 付款方式的一行
    ///
    /// - Parameter method: 付款方式
    init(_ method: LegacyPaymentMethod) {
        self.init(
            entity: .paymentMethod,
            key: method.name,
            fields: [
                "name": .string(method.name),
                "isCardless": .bool(method.isCardless),
                "isBankTransfer": .bool(method.isBankTransfer),
            ]
        )
    }

    /// 訂單來源的一行
    ///
    /// - Parameter source: 訂單來源
    init(_ source: LegacyOrderSource) {
        self.init(
            entity: .orderSource,
            key: source.name,
            fields: [
                "name": .string(source.name),
                "fees": .list(source.fees.map { DatasetValue($0) }),
                "acceptedPaymentMethods": .list(
                    source.acceptedPaymentMethods.map { DatasetValue($0) }
                ),
            ]
        )
    }

    /// 對帳狀態的一行
    ///
    /// - Parameter name: 對帳狀態名稱
    init(reconciliationStatus name: String) {
        self.init(entity: .reconciliationStatus, key: name, fields: ["name": .string(name)])
    }

    /// 費用項目的一行
    ///
    /// - Parameter item: 費用項目
    init(_ item: LegacyFeeItem) {
        self.init(
            entity: .feeItem,
            key: item.name,
            fields: [
                "name": .string(item.name),
                "calculation": .string(item.calculation),
                "rateBase": .string(item.rateBase),
                "rounding": .string(item.rounding),
                "defaultValue": DatasetValue(item.defaultValue),
                "appliesToNewOrders": .bool(item.appliesToNewOrders),
            ]
        )
    }

    /// 開團的一行
    ///
    /// - Parameter campaign: 開團
    init(_ campaign: LegacyCampaign) {
        self.init(
            entity: .campaign,
            key: campaign.id,
            fields: [
                "id": .string(campaign.id),
                "name": .string(campaign.name),
                "openDate": DatasetValue(campaign.openDate),
                "closeDate": DatasetValue(campaign.closeDate),
                "status": .string(campaign.statusRaw),
                "settledDate": DatasetValue(campaign.settledDate),
                "notes": .string(campaign.notes),
            ]
        )
    }

    /// 行事曆提醒的一行
    ///
    /// - Parameter link: 行事曆提醒
    init(_ link: LegacyReminderLink) {
        self.init(
            entity: .campaignReminderLink,
            key: "\(link.campaignID)/\(link.eventIdentifier)",
            fields: [
                "campaignId": .string(link.campaignID),
                "eventIdentifier": .string(link.eventIdentifier),
                "reminderTimestamp": DatasetValue(link.reminderTimestamp),
            ]
        )
    }

    /// 訂單的一行
    ///
    /// - Parameter order: 訂單
    init(_ order: LegacyOrder) {
        self.init(
            entity: .order,
            key: order.id,
            fields: [
                "id": .string(order.id),
                "customerName": .string(order.customer.name),
                "customerInitials": .string(order.customer.initials),
                "customerTier": .string(order.customer.tier.rawValue),
                "status": .string(order.status.rawValue),
                "currency": .string(order.currency),
                "date": DatasetValue(order.date),
                "items": .list(order.items.map { DatasetValue($0) }),
                "itemCost": DatasetValue(order.itemCost),
                "domesticShipping": DatasetValue(order.domesticShipping),
                "internationalShipping": DatasetValue(order.internationalShipping),
                "foreignDomesticShipping": DatasetValue(order.foreignDomesticShipping),
                "chargedAmount": DatasetValue(order.chargedAmount),
                "cardlessDeductionAmount": DatasetValue(order.cardlessDeductionAmount),
                "cardlessSupplementAmount": DatasetValue(order.cardlessSupplementAmount),
                "orderSource": .string(order.orderSource),
                "categories": DatasetValue(order.categories),
                "paymentMethod": .string(order.paymentMethod),
                "notes": .string(order.notes),
                "reconciliationStatus": .string(order.reconciliationStatus),
                "campaignNames": DatasetValue(order.campaignNames),
                "paymentReceiptStatus": .string(order.paymentReceiptStatus),
                "photos": DatasetValue(order.photoHashes),
                "mergedSourceIds": DatasetValue(order.mergedSourceIDs),
                "feeEntries": .list(order.feeEntries.map { DatasetValue($0) }),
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
