//
//  DatasetSerializationKeysTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 資料庫新增了欄位卻沒有寫進資料集時，兩邊的 checksum 會在內容不同時仍然相同；這裡讓測試先失敗
struct DatasetSerializationKeysTests {

    // MARK: - Properties

    /// 每一種 SwiftData 紀錄對應的資料集種類
    private let entities: [String: DatasetEntity] = [
        "CampaignRecord": .campaign,
        "CampaignReminderRecord": .campaignReminderLink,
        "CategoryRecord": .category,
        "FeeItemRecord": .feeItem,
        "OrderRecord": .order,
        "OrderSourceRecord": .orderSource,
        "PaymentMethodRecord": .paymentMethod,
        "ReconciliationStatusRecord": .reconciliationStatus,
    ]

    /// 不寫進資料集的紀錄：幣別清單是可以重新下載的快取，不是帳本內容
    private let excludedRecords: Set<String> = ["CurrencyMetadataRecord"]

    /// 不寫進資料集的內嵌值屬性：SwiftData 沒有保存商品項目的識別碼，每次讀出都不同
    private let excludedItemProperties: Set<String> = ["id"]

    /// 名稱和 SwiftData 屬性不同的欄位
    private let renamedKeys: [DatasetEntity: [String: String]] = [
        .campaign: ["status": "statusRaw"],
        .campaignReminderLink: ["campaignId": "campaignID"],
        .order: [
            "customerInitials": "customer",
            "customerName": "customer",
            "customerTier": "customer",
            "mergedSourceIds": "mergedSourceIDs",
        ],
    ]

    /// 每一種紀錄各一筆，內嵌的清單都有一個元素
    private let dataset = ParityDataset(
        categories: ["Tea"],
        paymentMethods: [ParityPaymentMethod(name: "Cash")],
        orderSources: [
            ParityOrderSource(
                name: "Shop",
                fees: [ParityFeeValue(feeItemName: "Tax", value: 1)],
                acceptedPaymentMethods: [
                    ParityAcceptedPaymentMethod(paymentMethodName: "Cash"),
                ]
            ),
        ],
        reconciliationStatuses: ["Done"],
        feeItems: [ParityFeeItem(name: "Tax")],
        campaigns: [ParityCampaign(id: "c1")],
        reminderLinks: [
            ParityReminderLink(
                campaignID: "c1",
                eventIdentifier: "e1",
                reminderTimestampEpochMillis: "2026-04-12T21:20:00.000+08:00"
            ),
        ],
        orders: [
            ParityOrder(
                id: "A0001",
                items: [ParityOrder.Item()],
                feeEntries: [ParityFeeEntry(name: "Tax", value: 1)]
            ),
        ]
    )

    // spectra-scenario: ledger-dataset-checksum / An attribute is added to the order record
    /// 驗證每一種紀錄寫出的欄位等於目前 schema 的儲存屬性
    ///
    /// - Throws: 遷移計畫沒有版本，或資料庫無法讀寫時拋出錯誤
    @Test
    func lines_每一種紀錄_欄位等於儲存屬性() throws {
        // Given
        let targetSchema = try #require(BuyLedgerMigrationPlan.schemas.last, "遷移計畫沒有任何版本")
        let storedProperties = Dictionary(
            uniqueKeysWithValues: Schema(versionedSchema: targetSchema).entities
                .filter { !excludedRecords.contains($0.name) }
                .map { ($0.name, Set($0.attributes.map(\.name) + $0.relationships.map(\.name))) }
        )

        // When
        let snapshot = try LegacyLedgerSnapshot(includingPhotoHashesIn: dataset.makeContainer())
        let lines = LedgerDatasetChecksum(snapshot: snapshot).lines()
        let serializedProperties = entities.mapValues { entity in
            let keys = lines
                .filter {
                    $0.entity == entity
                }
                .flatMap(\.fields)
                .map(\.key)
            return Set(
                keys.map {
                    renamedKeys[entity]?[$0] ?? $0
                }
            )
        }

        // Then
        try #require(!storedProperties.isEmpty)
        #expect(Set(serializedProperties.keys) == Set(storedProperties.keys))
        for (record, properties) in storedProperties {
            let differences = properties.symmetricDifference(serializedProperties[record] ?? [])
            #expect(differences.isEmpty, "\(record) 的欄位和資料集不同")
        }
    }

    /// 驗證內嵌值寫出的欄位等於型別的儲存屬性
    ///
    /// - Throws: 資料庫無法讀寫，或找不到要比較的內嵌值時拋出錯誤
    @Test
    func lines_內嵌的值_欄位等於儲存屬性() throws {
        // Given
        let customer = LedgerCustomer(name: "Amy", initials: "AM", tier: .regular)
        let item = LedgerOrderItem(id: UUID(1), name: "Item", quantity: 1, unitPrice: 0)
        let feeEntry = PersistedFeeEntry(
            name: "Tax",
            calculation: "rate",
            rateBase: "chargedAmount",
            rounding: "unrounded",
            value: 0,
            origin: "other"
        )
        let feeValue = PersistedFeeItemValue(feeItemName: "Tax", value: 0)
        let acceptedPaymentMethod = PersistedAcceptedPaymentMethod(
            paymentMethodName: "Cash",
            fees: []
        )

        // When
        let snapshot = try LegacyLedgerSnapshot(includingPhotoHashesIn: dataset.makeContainer())
        let lines = LedgerDatasetChecksum(snapshot: snapshot).lines()
        let order = try #require(lines.first { $0.entity == .order }).fields
        let orderSource = try #require(lines.first { $0.entity == .orderSource }).fields

        // Then
        #expect(
            Set(order.map(\.key).filter { $0.hasPrefix("customer") })
                == Set(propertyNames(of: customer).map { "customer\($0.capitalized)" })
        )
        #expect(
            try elementKeys(of: "items", in: order)
                == propertyNames(of: item).subtracting(excludedItemProperties)
        )
        #expect(try elementKeys(of: "feeEntries", in: order) == propertyNames(of: feeEntry))
        #expect(try elementKeys(of: "fees", in: orderSource) == propertyNames(of: feeValue))
        #expect(
            try elementKeys(of: "acceptedPaymentMethods", in: orderSource)
                == propertyNames(of: acceptedPaymentMethod)
        )
    }
}

// MARK: - Private Method

private extension DatasetSerializationKeysTests {

    /// 取得型別的儲存屬性名稱
    ///
    /// - Parameter value: 任一個值
    /// - Returns: 儲存屬性的名稱
    func propertyNames(of value: Any) -> Set<String> {
        Set(Mirror(reflecting: value).children.compactMap(\.label))
    }

    /// 取得清單欄位第一個元素的欄位名稱
    ///
    /// - Parameters:
    ///   - name: 清單欄位的名稱
    ///   - fields: 一行的全部欄位
    /// - Returns: 元素的欄位名稱
    /// - Throws: 找不到這個欄位，或它不是有元素的清單時拋出錯誤
    func elementKeys(
        of name: String,
        in fields: KeyValuePairs<String, DatasetValue>
    ) throws -> Set<String> {
        let field = try #require(fields.first { $0.key == name })
        guard case .list(let elements) = field.value,
              case .fields(let elementFields)? = elements.first else {
            throw ParityFixtureError.invalidInput(reason: "\(name) 不是有元素的清單")
        }
        return Set(elementFields.map(\.key))
    }
}
