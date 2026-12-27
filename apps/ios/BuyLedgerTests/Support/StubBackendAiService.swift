//
//  StubBackendAiService.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

@testable import BuyLedger

/// 固定發放同一個假憑證並提供同一份選單的能力，不連網；AI 摘要的替身不檢查憑證
final class StubBackendAiService: KotlinBase, SharedCapabilities.BackendAiService {

    // MARK: - Internal Method

    /// 固定發放假的 access token
    ///
    /// - Parameter providerId: 不使用
    /// - Returns: 可以使用 3,540 秒的假憑證
    func issueCredential(
        providerId: String
    ) async throws -> any SharedCapabilities.AiCredentialIssueResult {
        SharedCapabilities.AiCredentialIssueResult.Issued(
            credential: SharedCapabilities.IssuedAiCredential(
                type: "access_token",
                secret: SharedCapabilities.SecretText(value: "stub-credential"),
                expiresAfterSeconds: 3_540
            )
        )
    }

    /// 回傳測試使用的兩個模型
    ///
    /// - Returns: 供應商是 `anthropic` 的選單
    func fetchModelMenu() async throws -> any SharedCapabilities.AiModelMenuResult {
        SharedCapabilities.AiModelMenuResult.Success(
            providers: [
                SharedCapabilities.AiMenuProvider(
                    id: "anthropic",
                    defaultModel: "claude-sonnet-5-6",
                    models: ["claude-sonnet-5-6", "claude-haiku-5-5"].map {
                        SharedCapabilities.AiMenuModel(id: $0, name: $0)
                    }
                ),
            ]
        )
    }
}
