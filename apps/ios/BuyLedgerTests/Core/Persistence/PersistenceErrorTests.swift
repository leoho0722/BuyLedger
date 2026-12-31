//
//  PersistenceErrorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/19.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// `PersistenceError` 的單元測試，涵蓋來源錯誤資訊的保留
struct PersistenceErrorTests {

    // spectra-scenario: persistence-error-contract / The original failure survives the boundary
    /// 驗證 `mapFetch` 把讀取失敗的錯誤包成 `.fetchFailed`，且保留來源錯誤的網域、代碼與說明
    ///
    /// - Throws: 錯誤不是 `.fetchFailed` 時由 `#require` 丟出測試斷言錯誤
    @Test
    func mapFetch_操作失敗_保留來源錯誤資訊() throws {
        // Given
        let sourceError = NSError(
            domain: "com.leoho.BuyLedger.persistence-test",
            code: 401,
            userInfo: [NSLocalizedDescriptionKey: "fetch unavailable"]
        )
        let context = ModelContext(
            TestContainerCreationLock().withLock {
                PersistenceContainer.InMemory(context: .testing).makeContainer()
            }
        )
        var actualError: PersistenceError?

        // When
        do {
            _ = try context.mapFetch { _ in throw sourceError }
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let bridgedError: NSError?
        switch error {
        case .fetchFailed(let underlying):
            bridgedError = underlying as NSError

        case .saveFailed, .containerCreationFailed:
            bridgedError = nil
        }
        let actualBridgedError = try #require(bridgedError)
        #expect(actualBridgedError.domain == sourceError.domain)
        #expect(actualBridgedError.code == sourceError.code)
        #expect(actualBridgedError.localizedDescription == sourceError.localizedDescription)
    }
}
