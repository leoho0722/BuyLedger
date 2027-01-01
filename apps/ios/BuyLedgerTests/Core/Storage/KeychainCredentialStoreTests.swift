//
//  KeychainCredentialStoreTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation
import Security
import Testing

@testable import BuyLedger

/// `KeychainCredentialStore` 的單元測試，使用模擬器真正的鑰匙圈
///
/// - Note: 每個測試使用不同的服務名稱，成功或失敗都在結束時刪除，不碰 App 使用的項目
struct KeychainCredentialStoreTests {

    /// 測試使用的假金鑰，每次不同，搜尋檔案時才不會找到以前留下的內容
    private let key = "test-own-key-\(UUID().uuidString)"

    /// 這個測試專用的服務名稱
    private let service = "BuyLedgerTests.\(UUID().uuidString).user-credentials"

    // spectra-scenario: api-key-handling / Clearing on iOS removes the synced key
    /// 驗證儲存後讀回相同的金鑰，再次儲存時換成新的，清除後讀不到
    ///
    /// - Throws: 鑰匙圈回報錯誤
    @Test("儲存、更換與清除後讀到對應的內容")
    func saveAndDeleteCredential_依序執行_讀到對應的內容() async throws {
        // Given
        defer {
            removeItems()
        }
        let store = KeychainCredentialStore(service: service)
        let empty = try await store.credential(for: "anthropic")

        // When
        try await store.save("test-previous-key", for: "anthropic")
        let previous = try await store.credential(for: "anthropic")
        try await store.save(key, for: "anthropic")
        let replaced = try await store.credential(for: "anthropic")
        try await store.deleteCredential(for: "anthropic")
        let deleted = try await store.credential(for: "anthropic")

        // Then
        #expect(empty == nil)
        #expect(previous == "test-previous-key")
        #expect(replaced == key)
        #expect(deleted == nil)
    }

    /// 驗證沒有存過時清除不算失敗，清除一個帳號不影響其他帳號與其他服務
    ///
    /// - Throws: 鑰匙圈回報錯誤
    @Test("清除只移除指定的帳號，沒有存過時不算失敗")
    func deleteCredential_其他帳號與服務_內容不變() async throws {
        // Given
        defer {
            removeItems()
        }
        let store = KeychainCredentialStore(service: service)
        let otherStore = KeychainCredentialStore(service: otherServiceName())
        try await store.save(key, for: "anthropic")
        try await otherStore.save("test-other-service-key", for: "anthropic")

        // When
        try await store.deleteCredential(for: "never-saved")
        let remaining = try await store.credential(for: "anthropic")
        try await store.deleteCredential(for: "anthropic")
        let otherCredential = try await otherStore.credential(for: "anthropic")

        // Then
        #expect(remaining == key)
        #expect(otherCredential == "test-other-service-key")
    }

    // spectra-scenario: api-key-handling / The saved key syncs through iCloud Keychain on iOS
    /// 驗證項目標記為可同步、解鎖過一次之後就能讀取，更換內容後屬性不變
    ///
    /// - Throws: 鑰匙圈回報錯誤，或找不到項目時由 `#require` 丟出測試失敗
    @Test("項目可同步而且第一次解鎖後就能讀取")
    func save_項目的屬性_可同步而且第一次解鎖後可讀() async throws {
        // Given
        defer {
            removeItems()
        }
        let store = KeychainCredentialStore(service: service)

        // When
        try await store.save("test-previous-key", for: "anthropic")
        let added = try itemAttributes()
        try await store.save(key, for: "anthropic")
        let updated = try itemAttributes()

        // Then
        for attributes in [added, updated] {
            #expect(attributes[kSecAttrSynchronizable as String] as? Bool == true)
            #expect(
                attributes[kSecAttrAccessible as String] as? String
                    == kSecAttrAccessibleAfterFirstUnlock as String
            )
        }
    }

    // spectra-scenario: api-key-handling / The saved key syncs through iCloud Keychain on iOS
    /// 驗證儲存後，除了鑰匙圈，`UserDefaults` 與 App 容器的檔案都找不到金鑰
    ///
    /// - Throws: 鑰匙圈回報錯誤，或有任何一處無法搜尋時丟出錯誤
    @Test("偏好與 App 的檔案都沒有金鑰")
    func save_儲存後_偏好與檔案沒有金鑰() async throws {
        // Given
        defer {
            removeItems()
        }
        let store = KeychainCredentialStore(service: service)
        try await store.save(key, for: "anthropic")

        // When
        let locations = try StoredContentSearch(text: key).locations()

        // Then
        #expect(locations == [.keychain])
    }

    /// 驗證內容不是文字時回報無法辨識，不當成沒有存過
    @Test("內容不是文字時回報無法辨識")
    func credential_內容不是文字_丟出無法辨識() async {
        // Given
        defer {
            removeItems()
        }
        let store = KeychainCredentialStore(service: service)
        let item: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: "anthropic",
            kSecAttrSynchronizable: true,
            kSecValueData: Data([0xFF, 0xFE, 0xFF]),
        ]
        let status = SecItemAdd(item as CFDictionary, nil)

        // When
        let error = await #expect(throws: CredentialStoreError.self) {
            try await store.credential(for: "anthropic")
        }

        // Then
        #expect(status == errSecSuccess)
        #expect(error == .keychainFailed(status: errSecDecode))
    }
}

// MARK: - Private Method

private extension KeychainCredentialStoreTests {

    /// 刪除測試存的全部項目，不使用受測的程式
    func removeItems() {
        for name in [service, otherServiceName()] {
            let query: [CFString: Any] = [
                kSecClass: kSecClassGenericPassword,
                kSecAttrService: name,
                kSecAttrSynchronizable: kSecAttrSynchronizableAny,
            ]
            SecItemDelete(query as CFDictionary)
        }
    }

    /// 取得另一個服務的名稱，確認內容不會互相影響
    ///
    /// - Returns: 由 `service` 加上後綴的名稱
    func otherServiceName() -> String {
        "\(service).other"
    }

    /// 讀取這個測試存的項目的屬性
    ///
    /// - Returns: 項目的屬性
    /// - Throws: 找不到項目時由 `#require` 丟出測試失敗
    func itemAttributes() throws -> [String: Any] {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrSynchronizable: kSecAttrSynchronizableAny,
            kSecReturnAttributes: true,
            kSecMatchLimit: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        try #require(status == errSecSuccess)
        return try #require(item as? [String: Any])
    }
}
