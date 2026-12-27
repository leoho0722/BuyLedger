//
//  SharedSecureCredentialStorage.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import BuyLedgerSharedCapabilities
import Foundation
import KotlinRuntime
import OSLog

/// 以 `CredentialStoreProtocol` 提供共用程式碼的安全儲存；紀錄只寫動作與錯誤碼，不寫金鑰
final class SharedSecureCredentialStorage: KotlinBase, SharedCapabilities.SecureCredentialStorage {

    // MARK: - Properties

    /// 取用安全儲存
    private let makeStore: MakeStore

    /// 寫下一筆紀錄
    private let record: Record

    // MARK: - Init

    /// 指定取用安全儲存與寫下紀錄的方式，建立時不取用
    ///
    /// - Parameters:
    ///   - makeStore: 每次讀寫時取用安全儲存
    ///   - record: 寫下一筆紀錄，預設寫進 `AppLogger.inference`
    init(
        makeStore: @escaping MakeStore,
        record: @escaping Record = { AppLogger.inference.error("\($0, privacy: .public)") }
    ) {
        self.makeStore = makeStore
        self.record = record
        super.init()
    }

    // MARK: - Internal Method

    /// 讀取一把金鑰
    ///
    /// - Parameter account: 帳號名稱
    /// - Returns: 找到的金鑰、沒有存過或失敗的原因
    func read(account: String) async throws -> any SharedCapabilities.CredentialReadResult {
        do throws(CredentialStoreError) {
            guard let credential = try await makeStore().credential(for: account) else {
                return SharedCapabilities.CredentialReadResult.Missing.shared
            }
            return SharedCapabilities.CredentialReadResult.Found(
                credential: SharedCapabilities.SecretText(value: credential)
            )
        } catch {
            return SharedCapabilities.CredentialReadResult.Failed(
                reason: failure(of: "讀取", error)
            )
        }
    }

    /// 儲存一把金鑰，已經有時換成新的
    ///
    /// - Parameters:
    ///   - account: 帳號名稱
    ///   - credential: 要儲存的金鑰
    /// - Returns: 儲存的結果
    func save(
        account: String,
        credential: SharedCapabilities.SecretText
    ) async throws -> any SharedCapabilities.CredentialWriteResult {
        do throws(CredentialStoreError) {
            try await makeStore().save(credential.reveal(), for: account)
            return SharedCapabilities.CredentialWriteResult.Succeeded.shared
        } catch {
            return SharedCapabilities.CredentialWriteResult.Failed(
                reason: failure(of: "儲存", error)
            )
        }
    }

    /// 清除一把金鑰；沒有存過時也算成功
    ///
    /// - Parameter account: 帳號名稱
    /// - Returns: 清除的結果
    func delete(
        account: String
    ) async throws -> any SharedCapabilities.CredentialWriteResult {
        do throws(CredentialStoreError) {
            try await makeStore().deleteCredential(for: account)
            return SharedCapabilities.CredentialWriteResult.Succeeded.shared
        } catch {
            return SharedCapabilities.CredentialWriteResult.Failed(
                reason: failure(of: "清除", error)
            )
        }
    }
}

// MARK: - Nested Types

extension SharedSecureCredentialStorage {

    /// 取用安全儲存
    ///
    /// - Returns: 目前使用的安全儲存
    typealias MakeStore = @Sendable () -> any CredentialStoreProtocol

    /// 寫下一筆紀錄
    ///
    /// - Parameter message: 要寫下的內容
    typealias Record = @Sendable (_ message: String) -> Void
}

// MARK: - Private Method

private extension SharedSecureCredentialStorage {

    /// 記錄錯誤碼並轉成共用程式碼的失敗原因
    ///
    /// - Parameters:
    ///   - operation: 沒有完成的動作
    ///   - error: 安全儲存的錯誤
    /// - Returns: 對應的失敗原因
    func failure(
        of operation: String,
        _ error: CredentialStoreError
    ) -> SharedCapabilities.CredentialStorageFailure {
        record("\(operation)自填金鑰失敗，錯誤碼 \(error.status)")
        return error.isUnavailable ? .UNAVAILABLE : .FAILED
    }
}
