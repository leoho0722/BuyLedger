//
//  CurrencyMetadataServicePreviewTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/23.
//

import Testing

@testable import BuyLedger

/// `CurrencyMetadataService` 的單元測試，涵蓋 Preview 環境的範例幣別
struct CurrencyMetadataServicePreviewTests {

    /// 驗證 Preview 讀取幣別時，回傳依代碼排序的範例幣別
    ///
    /// - Throws: 讀取快取失敗時丟出持久化讀取錯誤
    @Test
    func previewValue_讀取幣別_回傳排序後的範例幣別() async throws {
        // Given
        let service = CurrencyMetadataService.previewValue

        // When
        let codes = try await service.fetchCodes()

        // Then
        #expect(codes == ["CNY", "JPY", "KRW", "TWD", "USD"].map { CurrencyCode(rawValue: $0) })
    }

    /// 驗證 Preview 檢查快取時不重新抓取
    ///
    /// - Throws: 替身丟出錯誤時原樣丟出
    @Test
    func previewValue_檢查快取_不重新抓取() async throws {
        // Given
        let ttl = 7.0 * 24 * 60 * 60
        let service = CurrencyMetadataService.previewValue

        // When
        let isRefreshed = try await service.refreshIfStale(ttl)

        // Then
        #expect(isRefreshed == false)
    }
}
