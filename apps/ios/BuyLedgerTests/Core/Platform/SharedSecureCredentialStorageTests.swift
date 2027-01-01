//
//  SharedSecureCredentialStorageTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import BuyLedgerSharedCapabilities
import Foundation
import Security
import Testing

@testable import BuyLedger

/// `SharedSecureCredentialStorage` 的單元測試，涵蓋三種讀取結果、寫入結果與紀錄的內容
struct SharedSecureCredentialStorageTests {

    /// 測試使用的假金鑰
    private let key = "test-own-key-7f3a"

    /// 收下寫出的紀錄
    private let records = EventLog()

    /// 驗證存過的金鑰以遮蔽型別交回，沒有存過時回報沒有存過，兩者都不寫紀錄
    ///
    /// - Throws: 讀取丟出錯誤，或結果的型別不同時由 `#require` 丟出測試失敗
    @Test("存過與沒有存過各交回對應的結果")
    func read_存過與沒有存過_交回對應的結果() async throws {
        // Given
        let storage = makeStorage(store: MockCredentialStore(credentials: ["anthropic": key]))

        // When
        let found = try await storage.read(account: "anthropic")
        let missing = try await storage.read(account: "other")

        // Then
        let result = try #require(found as? SharedCapabilities.CredentialReadResult.Found)
        #expect(result.credential.reveal() == key)
        #expect(missing is SharedCapabilities.CredentialReadResult.Missing)
        #expect(records.events == [])
    }

    /// 驗證儲存後內容換成新的金鑰，清除後移除
    ///
    /// - Throws: 儲存或清除丟出錯誤
    @Test("儲存換成新的金鑰，清除後移除")
    func saveAndDelete_成功_更新保存的內容() async throws {
        // Given
        let store = MockCredentialStore(credentials: ["anthropic": "test-previous-key"])
        let storage = makeStorage(store: store)

        // When
        let saved = try await storage.save(
            account: "anthropic",
            credential: SharedCapabilities.SecretText(value: key)
        )
        let credentialsAfterSaving = await store.credentials
        let deleted = try await storage.delete(account: "anthropic")
        let credentialsAfterDeleting = await store.credentials

        // Then
        #expect(saved is SharedCapabilities.CredentialWriteResult.Succeeded)
        #expect(credentialsAfterSaving == ["anthropic": key])
        #expect(deleted is SharedCapabilities.CredentialWriteResult.Succeeded)
        #expect(credentialsAfterDeleting == [:])
        #expect(records.events == [])
    }

    // spectra-scenario: api-key-handling / The saved key cannot be read
    /// 驗證讀取、儲存與清除失敗時交回對應的原因，紀錄只有動作與錯誤碼
    ///
    /// - Parameter scenario: 安全儲存的錯誤碼與預期的原因
    /// - Throws: 讀寫丟出錯誤，或結果的型別不同時由 `#require` 丟出測試失敗
    @Test(
        "失敗時交回原因，紀錄不含金鑰",
        arguments: [
            // 沒有使用鑰匙圈的權限
            FailureScenario(status: errSecMissingEntitlement, isUnavailable: true),
            // 裝置沒有鑰匙圈
            FailureScenario(status: errSecNotAvailable, isUnavailable: true),
            // 裝置還沒解鎖過
            FailureScenario(status: errSecInteractionNotAllowed, isUnavailable: false),
            // 內容無法辨識
            FailureScenario(status: errSecDecode, isUnavailable: false),
        ]
    )
    func failure_各個動作_交回原因並只記錯誤碼(scenario: FailureScenario) async throws {
        // Given
        let storage = makeStorage(
            store: MockCredentialStore(
                credentials: ["anthropic": key],
                error: .keychainFailed(status: scenario.status)
            )
        )

        // When
        let read = try await storage.read(account: "anthropic")
        let saved = try await storage.save(
            account: "anthropic",
            credential: SharedCapabilities.SecretText(value: key)
        )
        let deleted = try await storage.delete(account: "anthropic")

        // Then
        let expectedReason: SharedCapabilities.CredentialStorageFailure =
            scenario.isUnavailable ? .UNAVAILABLE : .FAILED
        let readFailure = try #require(read as? SharedCapabilities.CredentialReadResult.Failed)
        let saveFailure = try #require(saved as? SharedCapabilities.CredentialWriteResult.Failed)
        let deleteFailure = try #require(
            deleted as? SharedCapabilities.CredentialWriteResult.Failed
        )
        #expect(readFailure.reason == expectedReason)
        #expect(saveFailure.reason == expectedReason)
        #expect(deleteFailure.reason == expectedReason)
        #expect(
            records.events == ["讀取", "儲存", "清除"].map {
                "\($0)自填金鑰失敗，錯誤碼 \(scenario.status)"
            }
        )
    }
}

// MARK: - Nested Types

extension SharedSecureCredentialStorageTests {

    /// 安全儲存的錯誤與預期的原因
    struct FailureScenario: Sendable {

        /// 鑰匙圈回報的錯誤碼
        let status: OSStatus

        /// 預期是否回報鑰匙圈不能使用，否則回報一般的失敗
        let isUnavailable: Bool
    }
}

// MARK: - Private Method

private extension SharedSecureCredentialStorageTests {

    /// 建立把紀錄寫進 `records` 的安全儲存能力
    ///
    /// - Parameter store: 實際保存金鑰的替身
    /// - Returns: 受測的能力
    func makeStorage(store: MockCredentialStore) -> SharedSecureCredentialStorage {
        let records = records
        return SharedSecureCredentialStorage(
            makeStore: { store },
            record: { records.append($0) }
        )
    }
}
