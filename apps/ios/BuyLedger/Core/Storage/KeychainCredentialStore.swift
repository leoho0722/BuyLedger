//
//  KeychainCredentialStore.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation
import Security

// MARK: - Protocol

/// 使用者自填金鑰的安全儲存介面
protocol CredentialStoreProtocol: Sendable {

    /// 讀取一把金鑰
    ///
    /// - Parameter account: 帳號名稱，每個帳號只有一把
    /// - Returns: 存過的金鑰；沒有存過時為 `nil`
    /// - Throws: 讀不到或內容無法辨識時丟出 `CredentialStoreError`
    func credential(for account: String) async throws(CredentialStoreError) -> String?

    /// 儲存一把金鑰，已經有時換成新的
    ///
    /// - Parameters:
    ///   - credential: 要儲存的金鑰
    ///   - account: 帳號名稱
    /// - Throws: 寫入失敗時丟出 `CredentialStoreError`，原本的金鑰不變
    func save(_ credential: String, for account: String) async throws(CredentialStoreError)

    /// 清除一把金鑰；沒有存過時不算失敗
    ///
    /// - Parameter account: 帳號名稱
    /// - Throws: 清除失敗時丟出 `CredentialStoreError`，原本的金鑰不變
    func deleteCredential(for account: String) async throws(CredentialStoreError)
}

// MARK: - Error

/// 安全儲存沒有完成的錯誤；只有系統的錯誤碼，不含金鑰
enum CredentialStoreError: Error, Equatable {

    /// 鑰匙圈的操作沒有完成
    ///
    /// - Parameter status: Security framework 回報的錯誤碼
    case keychainFailed(status: OSStatus)
}

// MARK: - Computed Properties

extension CredentialStoreError {

    /// Security framework 回報的錯誤碼
    var status: OSStatus {
        switch self {
        case .keychainFailed(let status):
            status
        }
    }

    /// 這台裝置或這個建置不能使用鑰匙圈，再試也不會成功
    var isUnavailable: Bool {
        switch status {
        case errSecMissingEntitlement, errSecNotAvailable, errSecUnimplemented:
            true

        default:
            false
        }
    }
}

// MARK: - Implementation

/// 把金鑰存成鑰匙圈的密碼項目，使用者開啟 iCloud 鑰匙圈時同步到其他裝置
struct KeychainCredentialStore {

    // MARK: - Properties

    /// 這組項目的服務名稱
    private let service: String

    // MARK: - Init

    /// 建立正式實作
    ///
    /// - Parameter service: 這組項目的服務名稱，不同用途的金鑰不可以相同
    init(service: String) {
        self.service = service
    }
}

// MARK: - CredentialStoreProtocol

extension KeychainCredentialStore: CredentialStoreProtocol {

    /// 讀取鑰匙圈的項目，不佔用呼叫端的 actor
    ///
    /// - Parameter account: 帳號名稱
    /// - Returns: 項目的內容；沒有項目時為 `nil`
    /// - Throws: 鑰匙圈回報錯誤，或內容不是 UTF-8 文字
    @concurrent
    func credential(for account: String) async throws(CredentialStoreError) -> String? {
        var query = itemQuery(for: account)
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status != errSecItemNotFound else {
            return nil
        }
        try check(status)
        guard let data = item as? Data, let credential = String(data: data, encoding: .utf8) else {
            throw .keychainFailed(status: errSecDecode)
        }
        return credential
    }

    /// 更新既有的項目，沒有時新增可同步的項目，不佔用呼叫端的 actor
    ///
    /// - Parameters:
    ///   - credential: 要儲存的金鑰
    ///   - account: 帳號名稱
    /// - Throws: 鑰匙圈回報錯誤
    @concurrent
    func save(_ credential: String, for account: String) async throws(CredentialStoreError) {
        let attributes: [CFString: Any] = [
            kSecValueData: Data(credential.utf8),
            // 可同步的項目不能用 `ThisDeviceOnly` 結尾的值
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock,
        ]
        let query = itemQuery(for: account)
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        guard updateStatus == errSecItemNotFound else {
            return try check(updateStatus)
        }
        var newItem = query.merging(attributes) { _, new in new }
        newItem[kSecAttrSynchronizable] = true
        let addStatus = SecItemAdd(newItem as CFDictionary, nil)
        guard addStatus == errSecDuplicateItem else {
            return try check(addStatus)
        }
        // 兩次呼叫之間剛好同步到其他裝置存的項目
        try check(SecItemUpdate(query as CFDictionary, attributes as CFDictionary))
    }

    /// 刪除鑰匙圈的項目，其他同步的裝置也會移除，不佔用呼叫端的 actor
    ///
    /// - Parameter account: 帳號名稱
    /// - Throws: 鑰匙圈回報錯誤
    @concurrent
    func deleteCredential(for account: String) async throws(CredentialStoreError) {
        let status = SecItemDelete(itemQuery(for: account) as CFDictionary)
        guard status != errSecItemNotFound else {
            return
        }
        try check(status)
    }
}

// MARK: - Private Method

private extension KeychainCredentialStore {

    /// 找到一個帳號項目的查詢條件
    ///
    /// - Parameter account: 帳號名稱
    /// - Returns: 不論有沒有同步都會找到的查詢條件
    func itemQuery(for account: String) -> [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            // 沒有這一項時，查詢找不到可同步的項目
            kSecAttrSynchronizable: kSecAttrSynchronizableAny,
        ]
    }

    /// 確認鑰匙圈的呼叫成功
    ///
    /// - Parameter status: 鑰匙圈回報的結果
    /// - Throws: 不是成功時丟出帶著錯誤碼的 `CredentialStoreError`
    func check(_ status: OSStatus) throws(CredentialStoreError) {
        guard status == errSecSuccess else {
            throw .keychainFailed(status: status)
        }
    }
}

#if DEBUG

// MARK: - Preview

/// Preview 使用的安全儲存：一直沒有存過金鑰，寫入不保留
struct PreviewCredentialStore {

    // MARK: - Init

    /// 建立只供 Preview 與測試環境使用的替身
    init() {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "PreviewCredentialStore 只能在 Preview、UI Test 或單元測試中使用"
        )
    }
}

// MARK: - CredentialStoreProtocol

extension PreviewCredentialStore: CredentialStoreProtocol {

    /// 固定回報沒有存過
    ///
    /// - Parameter account: 不使用
    /// - Returns: 固定為 `nil`
    func credential(for account: String) async throws(CredentialStoreError) -> String? {
        nil
    }

    /// 不寫入
    ///
    /// - Parameters:
    ///   - credential: 不使用
    ///   - account: 不使用
    func save(_ credential: String, for account: String) async throws(CredentialStoreError) {}

    /// 不刪除
    ///
    /// - Parameter account: 不使用
    func deleteCredential(for account: String) async throws(CredentialStoreError) {}
}

#endif
