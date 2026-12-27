//
//  OrderRecordPropertiesToFetchTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 訂單預取屬性清單的守門測試，確認新增欄位有同步加入共用清單
struct OrderRecordPropertiesToFetchTests {

    /// 驗證共用清單涵蓋除照片外的全部記錄屬性，比對與快照讀取訂單時都使用它
    ///
    /// - Throws: 原始碼、遷移計畫或 schema 缺少必要資料時丟出錯誤
    @Test
    func propertiesToFetchExcludingPhotos_清單與呼叫端共用_包含除照片外全部欄位() throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger")
        let sources = try [
            "Core/Persistence/Records/OrderRecord.swift",
            "Core/Migration/Snapshot/LegacyLedgerSnapshot.swift",
            "Features/Orders/Data/LegacyOrderReader.swift",
        ].map { try String(contentsOf: root.appending(path: $0), encoding: .utf8) }
        let recordSource = try #require(sources.first)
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

        // Then
        try #require(!expectedProperties.isEmpty)
        #expect(listedProperties == expectedProperties, "OrderRecord 新增儲存屬性時要同步加入共用預取清單")
        for source in sources.dropFirst() {
            #expect(
                source.contains(
                    "propertiesToFetch = OrderRecord.propertiesToFetchExcludingPhotos"
                )
            )
            #expect(!source.contains("propertiesToFetch = ["))
        }
    }
}
