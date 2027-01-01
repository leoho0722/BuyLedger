//
//  LedgerDifferenceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation
import Testing

@testable import BuyLedger

/// `LedgerDifference` 的單元測試
struct LedgerDifferenceTests {

    /// 驗證三種差異都找得出來並依種類與鍵排序，內容相同的紀錄不列出
    ///
    /// - Throws: 找差異失敗時丟出 `SharedLedgerError`
    @Test
    func findDifferences_三種差異_依種類與鍵列出位置與欄位() throws {
        // Given
        let legacy = makeSide([
            Row(entity: .order, key: "O1", fields: ["notes": "舊", "photos": "1", "status": "a"]),
            Row(entity: .category, key: "B", fields: ["name": "B"]),
            Row(entity: .category, key: "A", fields: ["name": "A"]),
        ])
        let shared = makeSide([
            Row(entity: .order, key: "O1", fields: ["notes": "新", "photos": "2", "status": "a"]),
            Row(entity: .category, key: "A", fields: ["name": "A"]),
            Row(entity: .category, key: "C", fields: ["name": "C"]),
        ])

        // When
        let differences = try LedgerRecordComparison(legacy: legacy, shared: shared)
            .findDifferences()

        // Then
        #expect(
            differences == [
                makeDifference(.category, "B", .onlyInLegacy, at: 2),
                makeDifference(.category, "C", .onlyInShared, at: 2),
                makeDifference(.order, "O1", .changed(fieldNames: ["notes", "photos"]), at: 1),
            ]
        )
    }

    /// 驗證鍵相同的多筆紀錄先消掉內容相同的，剩下的依序配對，多出來的算只有一邊有
    ///
    /// - Throws: 找差異失敗時丟出 `SharedLedgerError`
    @Test
    func findDifferences_同一個鍵有多筆_消掉相同的再依序配對() throws {
        // Given
        let legacy = makeSide([
            Row(entity: .campaignReminderLink, key: "C1/E1", fields: ["id": "E1", "time": "1"]),
            Row(entity: .campaignReminderLink, key: "C1/E1", fields: ["id": "E1", "time": "2"]),
            Row(entity: .campaignReminderLink, key: "C1/E1", fields: ["id": "E1", "time": "3"]),
        ])
        let shared = makeSide([
            Row(entity: .campaignReminderLink, key: "C1/E1", fields: ["id": "E1", "time": "2"]),
            Row(entity: .campaignReminderLink, key: "C1/E1", fields: ["id": "E1", "time": "4"]),
        ])

        // When
        let differences = try LedgerRecordComparison(legacy: legacy, shared: shared)
            .findDifferences()

        // Then
        #expect(
            differences == [
                makeDifference(
                    .campaignReminderLink,
                    "C1/E1",
                    .changed(fieldNames: ["time"]),
                    at: 1
                ),
                makeDifference(.campaignReminderLink, "C1/E1", .onlyInLegacy, at: 3),
            ]
        )
    }

    /// 驗證內容完全相同的重複紀錄只消掉一筆，多出來的仍然列出
    ///
    /// - Throws: 找差異失敗時丟出 `SharedLedgerError`
    @Test
    func findDifferences_內容相同的重複紀錄_多出來的算只有一邊有() throws {
        // Given
        let row = Row(entity: .campaign, key: "C1", fields: ["name": "團"])

        // When
        let differences = try LedgerRecordComparison(
            legacy: makeSide([row, row]),
            shared: makeSide([row])
        ).findDifferences()

        // Then
        #expect(differences == [makeDifference(.campaign, "C1", .onlyInLegacy, at: 2)])
    }

    /// 驗證名稱只差 Unicode 寫法的兩筆主檔各自列出，不會配對成同一筆
    ///
    /// - Throws: 找差異失敗時丟出 `SharedLedgerError`
    @Test
    func findDifferences_名稱只差Unicode寫法_列成兩筆差異() throws {
        // Given
        let composedName = "Caf\u{E9}"
        let decomposedName = "Cafe\u{301}"

        // When
        let differences = try LedgerRecordComparison(
            legacy: makeSide([
                Row(entity: .category, key: composedName, fields: ["name": composedName]),
            ]),
            shared: makeSide([
                Row(entity: .category, key: decomposedName, fields: ["name": decomposedName]),
            ])
        ).findDifferences()

        // Then
        #expect(composedName == decomposedName)
        #expect(
            differences == [
                makeDifference(.category, decomposedName, .onlyInShared, at: 1),
                makeDifference(.category, composedName, .onlyInLegacy, at: 1),
            ]
        )
    }

    /// 驗證逐筆雜湊不同卻找不出不同的欄位時失敗，不猜測是哪一種差異
    ///
    /// - Parameter testCase: 共用資料庫的欄位雜湊與預期的代碼
    @Test(arguments: InconsistentCase.all)
    func findDifferences_欄位雜湊不一致_丟出錯誤(testCase: InconsistentCase) {
        // Given
        let legacy = LedgerDifference.Side(
            records: [LedgerDatasetReport.Record(entity: .order, key: "O1", sha256: "a")],
            fieldHashes: { _, _ in [[LedgerDifference.FieldHash(name: "notes", sha256: "a")]] }
        )
        let shared = LedgerDifference.Side(
            records: [LedgerDatasetReport.Record(entity: .order, key: "O1", sha256: "b")],
            fieldHashes: { _, _ in testCase.sharedFieldHashes }
        )

        // When
        let error = #expect(throws: SharedLedgerError.self) {
            try LedgerRecordComparison(legacy: legacy, shared: shared).findDifferences()
        }

        // Then
        #expect(error == .failed(diagnosticCode: testCase.diagnosticCode))
    }

    /// 驗證兩邊對同一份內容算出相同的逐筆雜湊與逐欄位雜湊，找不出差異
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func side_兩邊內容相同_每個欄位的雜湊相同() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let orders = [
                LedgerOrder.fixture(
                    id: "A1",
                    customer: LedgerCustomer(name: "初始客戶", initials: "IN", tier: .regular),
                    status: .quoting,
                    currency: .usd,
                    date: Date(timeIntervalSince1970: 1_700_000_000),
                    items: [
                        LedgerOrderItem(id: UUID(1), name: "商品A", quantity: 2, unitPrice: 150),
                    ],
                    itemCost: 1_200,
                    domesticShipping: 60,
                    internationalShipping: 300,
                    foreignDomesticShipping: 80,
                    chargedAmount: 5_000,
                    cardlessDeductionAmount: 100,
                    cardlessSupplementAmount: 50,
                    orderSource: "蝦皮",
                    categories: ["美妝"],
                    paymentMethod: "信用卡",
                    notes: "初次備註",
                    reconciliationStatus: "待對帳",
                    campaignNames: ["春季團"],
                    paymentReceiptStatus: .received,
                    photos: [Data([1, 2, 3])],
                    mergedSourceIDs: ["BL-SRC-OLD"],
                    feeEntries: [
                        OrderFeeEntry.fixture(
                            name: "刷卡手續費",
                            rateBase: .foreignCardPayment,
                            value: 0.02
                        ),
                        OrderFeeEntry.fixture(
                            name: "平台手續費",
                            rounding: .roundUp,
                            value: 0.05,
                            origin: .orderSource
                        ),
                        OrderFeeEntry.fixture(
                            name: "金流手續費",
                            value: 0.01,
                            origin: .paymentMethod
                        ),
                    ]
                ),
                LedgerOrder.fixture(
                    id: "A2",
                    customer: LedgerCustomer(name: "更新後客戶", initials: "UD", tier: .vip),
                    status: .delivered,
                    currency: .jpy,
                    date: Date(timeIntervalSince1970: 1_800_000_000),
                    items: [
                        LedgerOrderItem(id: UUID(1), name: "商品B", quantity: 5, unitPrice: 300),
                    ],
                    itemCost: 2_400,
                    domesticShipping: 120,
                    internationalShipping: 450,
                    foreignDomesticShipping: 160,
                    chargedAmount: 8_000,
                    cardlessDeductionAmount: 200,
                    cardlessSupplementAmount: 75,
                    orderSource: "露天",
                    categories: ["3C"],
                    paymentMethod: "orders.edit.label.bankTransfer",
                    notes: "更新後備註",
                    reconciliationStatus: "對帳完成",
                    campaignNames: ["夏季團"],
                    paymentReceiptStatus: .pending,
                    photos: [],
                    mergedSourceIDs: ["BL-SRC-NEW-1", "BL-SRC-NEW-2"],
                    feeEntries: [
                        OrderFeeEntry.fixture(
                            name: "刷卡手續費",
                            rateBase: .foreignCardPayment,
                            value: 0.03
                        ),
                        OrderFeeEntry.fixture(
                            name: "平台手續費",
                            rounding: .roundUp,
                            value: 0.08,
                            origin: .orderSource
                        ),
                        OrderFeeEntry.fixture(
                            name: "金流手續費",
                            value: 0.02,
                            origin: .paymentMethod
                        ),
                    ]
                ),
            ]
            let campaign = Campaign.fixture(
                id: "C1",
                closeDate: Date(timeIntervalSince1970: 1_775_606_400),
                notes: "第一行\n\"第二行\"/結尾"
            )
            let reminderLink = CampaignReminderLink(
                eventIdentifier: "E1",
                reminderTimestamp: Date(timeIntervalSince1970: 1_775_520_000)
            )
            let identifiers = UUIDSequence()
            try await SharedOrderTestAccess(
                environment: environment,
                makeUUID: { identifiers.next() }
            ).putOrders(orders)
            try await SharedLookupTestAccess(environment: environment).putCategory("Cafe\u{301}")
            let campaigns = SharedCampaignTestAccess(environment: environment)
            try await campaigns.putCampaign(campaign)
            try await campaigns.putReminderLink(reminderLink, forCampaign: "C1")
            let snapshot = try await SharedLedgerSnapshotReader(environment: environment)
                .takeSnapshot()
            let report = try await environment.object.ledgerInspector().report(
                snapshot: snapshot.object,
                damagedPhotos: []
            )
            var legacyOrders = orders.map { LegacyOrder(OrderRecord(order: $0)) }
            legacyOrders[0].photoHashes = [
                "039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81",
            ]

            // When
            let legacySnapshot = LegacyLedgerSnapshot.fixture(
                categories: ["Cafe\u{301}"],
                campaigns: [LegacyCampaign(CampaignRecord(campaign: campaign))],
                reminderLinks: [
                    LegacyReminderLink(
                        campaignID: "C1",
                        eventIdentifier: "E1",
                        reminderTimestamp: reminderLink.reminderTimestamp
                    ),
                ],
                orders: legacyOrders
            )
            let legacy = LedgerDifference.Side(
                legacy: legacySnapshot,
                records: LedgerDatasetChecksum(snapshot: legacySnapshot).report().records
            )
            let shared = try LedgerDifference.Side(shared: snapshot, records: report.records)

            // Then
            let keys: [(entity: DatasetEntity, key: String)] = [
                (.category, "Cafe\u{301}"),
                (.campaign, "C1"),
                (.campaignReminderLink, "C1/E1"),
                (.order, "A1"),
                (.order, "A2"),
            ]
            #expect(legacy.records == shared.records)
            #expect(shared.records.map(\.entity) == keys.map(\.entity))
            for (entity, key) in keys {
                let legacyHashes = legacy.fieldHashes(entity, LedgerDifference.Key(key))
                let sharedHashes = shared.fieldHashes(entity, LedgerDifference.Key(key))
                #expect(sharedHashes.count == 1)
                #expect(legacyHashes == sharedHashes)
            }
            let statusHash = shared.fieldHashes(.order, LedgerDifference.Key("A1"))
                .flatMap(\.self)
                .first { $0.name == "status" }
            #expect(
                statusHash?.sha256
                    == "7ee4302d8b3c056a448a604bf96b2a9a0aa2a6b304456d466afa2451642fd1d5"
            )
            let comparison = LedgerRecordComparison(legacy: legacy, shared: shared)
            #expect(try comparison.findDifferences() == [])
        }
    }

    /// 驗證共用資料庫回傳不認得的紀錄種類時失敗，不當成沒有差異
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func side_不認得的紀錄種類_丟出錯誤() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let snapshot = try await SharedLedgerSnapshotReader(environment: environment)
                .takeSnapshot()
            let records = [SharedData.RawRecordHash(entity: "coupon", key: "K1", sha256: "a")]

            // When
            let error = #expect(throws: SharedLedgerError.self) {
                try LedgerDifference.Side(shared: snapshot, records: records)
            }

            // Then
            #expect(error == .failed(diagnosticCode: "unknownRecordEntity"))
        }
    }
}

// MARK: - Nested Types

extension LedgerDifferenceTests {

    /// 逐筆雜湊不同，欄位雜湊卻對不起來的情況
    struct InconsistentCase: CustomTestStringConvertible, Sendable {

        /// 所有對不起來的情況
        static let all = [
            Self(
                testDescription: "共用資料庫找不到這筆紀錄的欄位",
                sharedFieldHashes: [],
                diagnosticCode: "fieldHashesMissing"
            ),
            Self(
                testDescription: "兩邊的欄位名稱不同",
                sharedFieldHashes: [[LedgerDifference.FieldHash(name: "memo", sha256: "b")]],
                diagnosticCode: "fieldNamesMismatch"
            ),
            Self(
                testDescription: "每個欄位的雜湊都相同",
                sharedFieldHashes: [[LedgerDifference.FieldHash(name: "notes", sha256: "a")]],
                diagnosticCode: "fieldHashesMismatch"
            ),
        ]

        /// 顯示在測試結果裡的情境名稱
        let testDescription: String

        /// 共用資料庫的欄位雜湊
        let sharedFieldHashes: [[LedgerDifference.FieldHash]]

        /// 預期的錯誤代碼
        let diagnosticCode: String
    }

    /// 比對用的一筆紀錄
    struct Row {

        /// 紀錄種類
        let entity: DatasetEntity

        /// 紀錄的鍵
        let key: String

        /// 欄位的內容，直接當成雜湊使用
        let fields: KeyValuePairs<String, String>
    }
}

// MARK: - Private Method

private extension LedgerDifferenceTests {

    /// 以固定的紀錄建立比對的一邊
    ///
    /// - Parameter rows: 每一筆紀錄
    /// - Returns: 比對的一邊
    func makeSide(_ rows: [Row]) -> LedgerDifference.Side {
        LedgerDifference.Side(
            records: rows.map { row in
                LedgerDatasetReport.Record(
                    entity: row.entity,
                    key: row.key,
                    sha256: row.fields.map { "\($0.key)=\($0.value)" }.joined(separator: ",")
                )
            },
            fieldHashes: { entity, key in
                rows
                    .filter { $0.entity == entity && LedgerDifference.Key($0.key) == key }
                    .map { row in
                        row.fields.map { field in
                            LedgerDifference.FieldHash(name: field.key, sha256: field.value)
                        }
                    }
            }
        )
    }

    /// 建立一筆預期的差異
    ///
    /// - Parameters:
    ///   - entity: 紀錄種類
    ///   - key: 紀錄的鍵
    ///   - kind: 差異的樣子
    ///   - position: 在這個種類內的位置
    /// - Returns: 差異
    func makeDifference(
        _ entity: DatasetEntity,
        _ key: String,
        _ kind: LedgerDifference.Kind,
        at position: Int
    ) -> LedgerDifference {
        LedgerDifference(
            entity: entity,
            key: LedgerDifference.Key(key),
            kind: kind,
            position: position
        )
    }
}
