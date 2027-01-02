//
//  CurrencyMetadataServicePreviewTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/23.
//

import Testing

@testable import BuyLedger

/// `CurrencyMetadataService` 的單元測試，涵蓋 Preview 環境的預置快取
struct CurrencyMetadataServicePreviewTests {

    /// 驗證 Preview 讀取幣別時，回傳預先放入的範例幣別，並依代碼的自然排序排列
    ///
    /// - Throws: 讀取快取失敗時丟出持久化讀取錯誤
    @Test
    func previewValue_讀取幣別_回傳排序後的範例幣別() async throws {
        // Given
        let service = TestContainerCreationLock().withLock {
            CurrencyMetadataService.previewValue
        }

        // When
        let codes = try await service.fetchCodes()

        // Then
        #expect(codes == ["CNY", "JPY", "KRW", "TWD", "USD"].map { CurrencyCode(rawValue: $0) })
    }

    /// 驗證 Preview 快取仍在七天期限內時，不重新抓取，也不發出請求
    ///
    /// - Throws: 讀取快取失敗，或發出請求時丟出錯誤
    /// - Note: 後端替身一律丟出錯誤，只要嘗試重新抓取就會丟出錯誤而不是回傳 `false`
    @Test
    func previewValue_檢查快取_不重新抓取也不發出請求() async throws {
        // Given
        let ttl = 7.0 * 24 * 60 * 60
        let service = TestContainerCreationLock().withLock {
            CurrencyMetadataService.previewValue
        }

        // When
        let isRefreshed = try await service.refreshIfStale(ttl)

        // Then
        #expect(isRefreshed == false)
    }
}
