//
//  UnsetCredentialStore.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

@testable import BuyLedger

/// 沒有指定結果的安全儲存，被呼叫就讓測試失敗
struct UnsetCredentialStore {}

// MARK: - CredentialStoreProtocol

extension UnsetCredentialStore: CredentialStoreProtocol {

    /// 讀取金鑰，沒有指定，被呼叫就讓測試失敗
    ///
    /// - Parameter account: 帳號名稱
    /// - Returns: 佔位的 `nil`
    func credential(for account: String) async throws(CredentialStoreError) -> String? {
        UnsetOperation(name: "CredentialStoreProtocol.credential").reportCall(arguments: account)
        return nil
    }

    /// 儲存金鑰，沒有指定，被呼叫就讓測試失敗
    ///
    /// - Parameters:
    ///   - credential: 不使用
    ///   - account: 帳號名稱
    func save(_ credential: String, for account: String) async throws(CredentialStoreError) {
        UnsetOperation(name: "CredentialStoreProtocol.save").reportCall(arguments: account)
    }

    /// 清除金鑰，沒有指定，被呼叫就讓測試失敗
    ///
    /// - Parameter account: 帳號名稱
    func deleteCredential(for account: String) async throws(CredentialStoreError) {
        UnsetOperation(name: "CredentialStoreProtocol.deleteCredential").reportCall(arguments: account)
    }
}
