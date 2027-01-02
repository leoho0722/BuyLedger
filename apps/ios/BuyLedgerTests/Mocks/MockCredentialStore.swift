//
//  MockCredentialStore.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

@testable import BuyLedger

/// 內容只留在記憶體的安全儲存，讀寫的錯誤由測試指定
actor MockCredentialStore {

    // MARK: - Properties

    /// 依帳號名稱存過的金鑰
    private(set) var credentials: [String: String]

    /// 每次讀取與寫入丟出的錯誤，沒有時成功
    private let error: CredentialStoreError?

    // MARK: - Init

    /// 建立安全儲存
    ///
    /// - Parameters:
    ///   - credentials: 一開始就存過的金鑰
    ///   - error: 每次讀取與寫入丟出的錯誤
    init(credentials: [String: String] = [:], error: CredentialStoreError? = nil) {
        self.credentials = credentials
        self.error = error
    }
}

// MARK: - CredentialStoreProtocol

extension MockCredentialStore: CredentialStoreProtocol {

    /// 讀取記憶體內的金鑰
    ///
    /// - Parameter account: 帳號名稱
    /// - Returns: 存過的金鑰；沒有存過時為 `nil`
    /// - Throws: 測試指定的錯誤
    func credential(for account: String) async throws(CredentialStoreError) -> String? {
        try throwIfNeeded()
        return credentials[account]
    }

    /// 把金鑰存在記憶體
    ///
    /// - Parameters:
    ///   - credential: 要儲存的金鑰
    ///   - account: 帳號名稱
    /// - Throws: 測試指定的錯誤
    func save(_ credential: String, for account: String) async throws(CredentialStoreError) {
        try throwIfNeeded()
        credentials[account] = credential
    }

    /// 從記憶體移除金鑰
    ///
    /// - Parameter account: 帳號名稱
    /// - Throws: 測試指定的錯誤
    func deleteCredential(for account: String) async throws(CredentialStoreError) {
        try throwIfNeeded()
        credentials[account] = nil
    }
}

// MARK: - Private Method

private extension MockCredentialStore {

    /// 測試有指定錯誤時丟出
    ///
    /// - Throws: 測試指定的錯誤
    func throwIfNeeded() throws(CredentialStoreError) {
        if let error {
            throw error
        }
    }
}
