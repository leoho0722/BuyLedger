//
//  OrderStatusTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/6/6.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderStatus` 的單元測試，涵蓋顯示文字與分組
struct OrderStatusTests {

    /// 驗證合併狀態使用固定的 `merged` 儲存值，避免既有資料無法讀回
    @Test
    func rawValue_合併狀態_儲存值為合併() {
        // Given

        // When
        let rawValue = OrderStatus.merged.rawValue

        // Then
        #expect(rawValue == "merged")
    }

    /// 驗證合併狀態的顯示文字，使用訂單清單的合併本地化鍵
    @Test
    func title_合併狀態_顯示合併鍵() {
        // Given

        // When
        let title = OrderStatus.merged.title

        // Then
        #expect(title.key == "orders.list.label.merged")
    }

    /// 驗證 `allCases` 的宣告順序中，合併狀態位於已取消之後
    ///
    /// - Throws: 狀態清單缺少預期 case 時丟出測試錯誤
    @Test
    func allCases_合併狀態_排在已取消之後() throws {
        // Given
        let allCases = OrderStatus.allCases

        // When
        let mergedIndex = try #require(allCases.firstIndex(of: .merged))
        let cancelledIndex = try #require(allCases.firstIndex(of: .cancelled))

        // Then
        #expect(mergedIndex > cancelledIndex)
    }

    /// 驗證已實現的狀態是明列的七種，不含合併、取消與報價
    @Test
    func isRealized_每個狀態_只有明列的七種為已實現() {
        // Given
        let statuses = OrderStatus.allCases

        // When
        let realizedStatuses = statuses.filter(\.isRealized)

        // Then
        #expect(
            realizedStatuses
                == [
                    .confirmed,
                    .purchased,
                    .shipping,
                    .partiallyArrived,
                    .arrived,
                    .delivered,
                    .pickedUp,
                ]
        )
    }

    /// 驗證已取貨狀態使用固定的 `pickedUp` 儲存值，避免既有資料無法讀回
    @Test
    func rawValue_已取貨狀態_儲存值為已取貨() {
        // Given

        // When
        let rawValue = OrderStatus.pickedUp.rawValue

        // Then
        #expect(rawValue == "pickedUp")
    }

    /// 驗證已取貨狀態的顯示文字，沿用共用的已取貨本地化鍵
    @Test
    func title_已取貨狀態_顯示已取貨鍵() {
        // Given

        // When
        let title = OrderStatus.pickedUp.title

        // Then
        #expect(title.key == "common.general.label.pickedUp")
    }

    /// 驗證 `allCases` 的宣告順序中，已取貨位於已交付之後
    ///
    /// - Throws: 狀態清單缺少預期 case 時丟出測試錯誤
    @Test
    func allCases_已取貨狀態_排在已交付之後() throws {
        // Given
        let allCases = OrderStatus.allCases

        // When
        let pickedUpIndex = try #require(allCases.firstIndex(of: .pickedUp))
        let deliveredIndex = try #require(allCases.firstIndex(of: .delivered))

        // Then
        #expect(pickedUpIndex > deliveredIndex)
    }
}
