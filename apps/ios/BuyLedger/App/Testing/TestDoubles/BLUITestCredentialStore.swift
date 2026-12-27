//
//  BLUITestCredentialStore.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

#if DEBUG

/// UI 測試使用的安全儲存，內容只留在記憶體，不碰鑰匙圈
///
/// 鑰匙圈的項目會同步到同一個 Apple 帳號的所有裝置，測試不可以讀寫
actor BLUITestCredentialStore {

    // MARK: - Properties

    /// 依帳號名稱存過的金鑰
    private var credentials: [String: String]

    // MARK: - Init

    /// 建立安全儲存
    ///
    /// - Parameter credentials: 一開始就存過的金鑰
    init(credentials: [String: String]) {
        self.credentials = credentials
    }
}

// MARK: - CredentialStoreProtocol

extension BLUITestCredentialStore: CredentialStoreProtocol {

    /// 讀取記憶體內的金鑰
    ///
    /// - Parameter account: 帳號名稱
    /// - Returns: 存過的金鑰；沒有存過時為 `nil`
    func credential(for account: String) async throws(CredentialStoreError) -> String? {
        credentials[account]
    }

    /// 把金鑰存在記憶體
    ///
    /// - Parameters:
    ///   - credential: 要儲存的金鑰
    ///   - account: 帳號名稱
    func save(_ credential: String, for account: String) async throws(CredentialStoreError) {
        credentials[account] = credential
    }

    /// 從記憶體移除金鑰
    ///
    /// - Parameter account: 帳號名稱
    func deleteCredential(for account: String) async throws(CredentialStoreError) {
        credentials[account] = nil
    }
}

#endif
