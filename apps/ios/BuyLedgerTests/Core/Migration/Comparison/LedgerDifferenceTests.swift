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
    func find_三種差異_依種類與鍵列出位置與欄位() throws {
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
        let differences = try LedgerDifference.find(legacy: legacy, shared: shared)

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
    func find_同一個鍵有多筆_消掉相同的再依序配對() throws {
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
        let differences = try LedgerDifference.find(legacy: legacy, shared: shared)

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
    func find_內容相同的重複紀錄_多出來的算只有一邊有() throws {
        // Given
        let row = Row(entity: .campaign, key: "C1", fields: ["name": "團"])

        // When
        let differences = try LedgerDifference.find(
            legacy: makeSide([row, row]),
            shared: makeSide([row])
        )

        // Then
        #expect(differences == [makeDifference(.campaign, "C1", .onlyInLegacy, at: 2)])
    }

    /// 驗證名稱只差 Unicode 寫法的兩筆主檔各自列出，不會配對成同一筆
    ///
    /// - Throws: 找差異失敗時丟出 `SharedLedgerError`
    @Test
    func find_名稱只差Unicode寫法_列成兩筆差異() throws {
        // Given
        let composedName = "Caf\u{E9}"
        let decomposedName = "Cafe\u{301}"

        // When
        let differences = try LedgerDifference.find(
            legacy: makeSide([
                Row(entity: .category, key: composedName, fields: ["name": composedName]),
            ]),
            shared: makeSide([
                Row(entity: .category, key: decomposedName, fields: ["name": decomposedName]),
            ])
        )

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
    @Test(arguments: InconsistentCase.allCases)
    func find_欄位雜湊不一致_丟出錯誤(testCase: InconsistentCase) {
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
            try LedgerDifference.find(legacy: legacy, shared: shared)
        }

        // Then
        #expect(error == .failed(diagnosticCode: testCase.diagnosticCode))
    }

    /// 驗證只有訂單的 `photos` 欄位算照片不同，排除照片後留下其他欄位
    @Test
    func excludingPhotos_各種差異_只略過訂單的照片欄位() {
        // Given
        let photoOnly = makeDifference(.order, "O1", .changed(fieldNames: ["photos"]), at: 1)
        let mixed = makeDifference(.order, "O2", .changed(fieldNames: ["notes", "photos"]), at: 2)
        let missingOrder = makeDifference(.order, "O3", .onlyInShared, at: 3)
        let campaign = makeDifference(.campaign, "C1", .changed(fieldNames: ["notes"]), at: 1)
        let differences = [photoOnly, mixed, missingOrder, campaign]

        // When
        let photoFlags = differences.map(\.includesPhotos)
        let remainingDifferences = differences.map { $0.excludingPhotos() }

        // Then
        #expect(photoFlags == [true, true, false, false])
        #expect(
            remainingDifferences == [
                nil,
                makeDifference(.order, "O2", .changed(fieldNames: ["notes"]), at: 2),
                missingOrder,
                campaign,
            ]
        )
    }

    /// 驗證兩邊對同一份內容算出相同的逐筆雜湊與逐欄位雜湊，找不出差異
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func side_兩邊內容相同_每個欄位的雜湊相同() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let orders = [
                OrderServiceTestSupport.makeFullFieldOrder(
                    id: "A1",
                    variant: .original,
                    photos: [Data([1, 2, 3])]
                ),
                OrderServiceTestSupport.makeFullFieldOrder(
                    id: "A2",
                    variant: .updated,
                    photos: []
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
            try await AlignmentTestSupport.saveSharedOrders(orders, in: environment)
            try await AlignmentTestSupport.addSharedCategories(["Cafe\u{301}"], in: environment)
            let campaignService = SharedCampaignTestAccess(environment: environment).service
            try await campaignService.saveCampaign(campaign)
            try await campaignService.saveReminderLink("C1", reminderLink)
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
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
            #expect(try LedgerDifference.find(legacy: legacy, shared: shared) == [])
        }
    }

    /// 驗證共用資料庫回傳不認得的紀錄種類時失敗，不當成沒有差異
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func side_不認得的紀錄種類_丟出錯誤() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let snapshot = try await AlignmentTestSupport.takeSnapshot(of: environment)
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
    enum InconsistentCase: CaseIterable, Sendable {

        /// 共用資料庫找不到這筆紀錄的欄位
        case missingRecord

        /// 兩邊的欄位名稱不同
        case differentNames

        /// 每個欄位的雜湊都相同
        case equalFields

        /// 共用資料庫的欄位雜湊
        var sharedFieldHashes: [[LedgerDifference.FieldHash]] {
            switch self {
            case .missingRecord:
                []

            case .differentNames:
                [[LedgerDifference.FieldHash(name: "memo", sha256: "b")]]

            case .equalFields:
                [[LedgerDifference.FieldHash(name: "notes", sha256: "a")]]
            }
        }

        /// 預期的錯誤代碼
        var diagnosticCode: String {
            switch self {
            case .missingRecord:
                "fieldHashesMissing"

            case .differentNames:
                "fieldNamesMismatch"

            case .equalFields:
                "fieldHashesMismatch"
            }
        }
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
