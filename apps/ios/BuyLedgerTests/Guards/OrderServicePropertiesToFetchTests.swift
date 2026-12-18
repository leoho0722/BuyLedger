//
//  OrderServicePropertiesToFetchTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 訂單預取屬性清單的守門測試，確認新增欄位有同步加入共用清單
struct OrderServicePropertiesToFetchTests {

    // spectra-scenario: order-photo-attachments / Rewriting orders for a renamed fee item reads no photo bytes
    /// 驗證共用清單涵蓋除照片外的全部記錄屬性，並由讀取與改名服務共用
    ///
    /// - Throws: 原始碼、遷移計畫或 schema 缺少必要資料時丟出錯誤
    @Test
    func propertiesToFetchExcludingPhotos_清單與呼叫端共用_包含除照片外全部欄位() throws {
        // Given
        let recordURL = TestPaths.iosRoot.appending(
            path: "BuyLedger/Core/Persistence/Records/OrderRecord.swift",
            directoryHint: .notDirectory
        )
        let orderServiceURL = TestPaths.iosRoot.appending(
            path: "BuyLedger/Features/Orders/Data/OrderService.swift",
            directoryHint: .notDirectory
        )
        let feeItemRecordsURL = TestPaths.iosRoot.appending(
            path: "BuyLedger/Features/Lookups/Data/FeeItemRecords.swift",
            directoryHint: .notDirectory
        )
        let recordSource = try String(contentsOf: recordURL, encoding: .utf8)
        let orderServiceSource = try String(contentsOf: orderServiceURL, encoding: .utf8)
        let feeItemRecordsSource = try String(contentsOf: feeItemRecordsURL, encoding: .utf8)
        let targetSchema = try #require(BuyLedgerMigrationPlan.schemas.last, "遷移計畫沒有任何版本")
        let schema = Schema(versionedSchema: targetSchema)
        let entity = try #require(schema.entities.first { $0.name == "OrderRecord" })
        let expectedProperties = Set(entity.attributes.map(\.name)).subtracting(["photos"])

        // When
        let marker = "static var propertiesToFetchExcludingPhotos: [PartialKeyPath<OrderRecord>] {"
        let declaration = try #require(recordSource.range(of: marker), "找不到共用預取欄位清單")
        let remainder = recordSource[declaration.upperBound...]
        let listStart = try #require(remainder.firstIndex(of: "["), "共用預取欄位清單沒有起點")
        let list = remainder[remainder.index(after: listStart)...]
        let listEnd = try #require(list.firstIndex(of: "]"), "共用預取欄位清單沒有結尾")
        let names = list[..<listEnd]
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.hasPrefix("\\.") }
            .map {
                String($0.dropFirst(2)).trimmingCharacters(in: CharacterSet(charactersIn: ","))
            }
        let listedProperties = Set(names)
        let sharedListReference = "OrderRecord.propertiesToFetchExcludingPhotos"

        // Then
        try #require(!expectedProperties.isEmpty)
        #expect(listedProperties == expectedProperties, "OrderRecord 新增儲存屬性時要同步加入共用預取清單")
        #expect(
            orderServiceSource.contains("descriptor.propertiesToFetch = \(sharedListReference)")
        )
        #expect(
            feeItemRecordsSource.contains("descriptor.propertiesToFetch = \(sharedListReference)")
        )
        // 兩個呼叫端都不再自行列清單，OrderService 只剩讀照片那一處
        #expect(!feeItemRecordsSource.contains("propertiesToFetch = ["))
        #expect(orderServiceSource.components(separatedBy: "propertiesToFetch = [").count == 2)
        #expect(orderServiceSource.contains("propertiesToFetch = [\\.photos]"))
    }
}
