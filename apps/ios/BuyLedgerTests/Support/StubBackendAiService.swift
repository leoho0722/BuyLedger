//
//  StubBackendAiService.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

@testable import BuyLedger

/// 固定回報後端不再提供 AI 摘要的能力，不連網
final class StubBackendAiService: KotlinBase, SharedCapabilities.BackendAiService {

    // MARK: - Internal Method

    /// 固定回報不再提供
    ///
    /// - Parameter providerId: 不使用
    /// - Returns: 不再提供
    func issueCredential(
        providerId: String
    ) async throws -> any SharedCapabilities.AiCredentialIssueResult {
        SharedCapabilities.AiCredentialIssueResult.NotOffered.shared
    }

    /// 回傳沒有供應商的選單
    ///
    /// - Returns: 空的選單
    func fetchModelMenu() async throws -> any SharedCapabilities.AiModelMenuResult {
        SharedCapabilities.AiModelMenuResult.Success(providers: [])
    }
}
