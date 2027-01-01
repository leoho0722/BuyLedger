//
//  SharedBackendAIProvider.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import BuyLedgerSharedCapabilities
import Foundation
import KotlinRuntime

/// 以 `BackendClient` 取得共用程式碼使用的 AI 憑證與模型選單
///
/// 每次呼叫只取一次；保存、到期與換新由共用程式碼決定
final class SharedBackendAIProvider: KotlinBase, SharedCapabilities.BackendAIService {

    // MARK: - Properties

    /// 取用後端的用戶端
    private let makeClient: MakeClient

    /// 產生一次憑證請求的金鑰對
    private let makeKeyPair: MakeKeyPair

    // MARK: - Init

    /// 指定取用用戶端與產生金鑰對的方式，建立時都不取用
    ///
    /// - Parameters:
    ///   - makeClient: 每次請求時取用後端的用戶端
    ///   - makeKeyPair: 每次取得憑證時產生金鑰對，預設產生新的
    init(
        makeClient: @escaping MakeClient,
        makeKeyPair: @escaping MakeKeyPair = { AICredentialKeyPair() }
    ) {
        self.makeClient = makeClient
        self.makeKeyPair = makeKeyPair
        super.init()
    }

    // MARK: - Internal Method

    /// 取得一個供應商的憑證，每次都使用新的金鑰對
    ///
    /// - Parameter providerId: 供應商代碼
    /// - Returns: 憑證、不再提供，或失敗的類別；解不開時和回應讀不懂相同
    /// - Throws: 呼叫端被取消而請求失敗時丟出 `CancellationError`
    func issueCredential(
        providerId: String
    ) async throws -> any SharedCapabilities.AICredentialIssueResult {
        let keyPair = makeKeyPair()
        do {
            let body = try JSONEncoder().encode(
                AICredentialsRequest(provider: providerId, publicKey: keyPair.publicKey)
            )
            let response = try await makeClient().fetchResponse(.aiCredentials(body: body))
            // 後端不再提供這個供應商；其他狀態碼帶著同一個代碼時仍是失敗，重試可能成功
            if response.statusCode == 400, response.errorCode == "unsupported_provider" {
                return SharedCapabilities.AICredentialIssueResult.NotOffered.shared
            }
            let content = try response.value(AICredentialsResponse.self)
            let secret = try keyPair.open(content.sealedKey, providerID: providerId)
            return SharedCapabilities.AICredentialIssueResult.Issued(
                credential: SharedCapabilities.IssuedAICredential(
                    type: content.credentialType,
                    secret: SharedCapabilities.SecretText(value: secret),
                    expiresAfterSeconds: content.expiresAfter
                )
            )
        } catch {
            // 取消時底層丟出傳輸錯誤，不能當成失敗結果交回
            try Task.checkCancellation()
            guard let apiError = error as? APIError else {
                return SharedCapabilities.AICredentialIssueResult.Failed(
                    failure: SharedCapabilities.NetworkFailure.Unclassified.shared
                )
            }
            return SharedCapabilities.AICredentialIssueResult.Failed(
                failure: apiError.sharedNetworkFailure
            )
        }
    }

    /// 取得可以選擇的模型
    ///
    /// - Returns: 回應中的全部供應商或失敗的類別
    /// - Throws: 呼叫端被取消而請求失敗時丟出 `CancellationError`
    func fetchModelMenu() async throws -> any SharedCapabilities.AIModelMenuResult {
        do throws(APIError) {
            let response = try await makeClient().value(AIModelsResponse.self, from: .aiModels)
            return SharedCapabilities.AIModelMenuResult.Success(
                providers: response.providers.map(menuProvider(from:))
            )
        } catch {
            // 取消時底層丟出傳輸錯誤，不能當成失敗結果交回
            try Task.checkCancellation()
            return SharedCapabilities.AIModelMenuResult.Failed(
                failure: error.sharedNetworkFailure
            )
        }
    }
}

// MARK: - Nested Types

extension SharedBackendAIProvider {

    /// 取用後端的用戶端
    ///
    /// - Returns: 目前使用的用戶端
    typealias MakeClient = @Sendable () -> BackendClient

    /// 產生一次憑證請求的金鑰對
    ///
    /// - Returns: 沒有用過的金鑰對
    typealias MakeKeyPair = @Sendable () -> AICredentialKeyPair
}

// MARK: - Private Method

private extension SharedBackendAIProvider {

    /// 把回應的供應商轉成共用的型別
    ///
    /// - Parameter provider: 回應的供應商
    /// - Returns: 模型選單的供應商
    func menuProvider(
        from provider: AIModelsResponse.Provider
    ) -> SharedCapabilities.AIMenuProvider {
        SharedCapabilities.AIMenuProvider(
            id: provider.id,
            defaultModel: provider.defaultModel,
            models: provider.models.map {
                SharedCapabilities.AIMenuModel(id: $0.id, name: $0.name)
            }
        )
    }
}
