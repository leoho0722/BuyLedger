//
//  AiSummaryProviderCatalogParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

/// AI 摘要供應商目錄的案例表：代碼、模型與內建金鑰的設定名稱
struct AiSummaryProviderCatalogParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "ai-summary-provider-catalog"
}

// MARK: - Nested Types

extension AiSummaryProviderCatalogParity {

    /// 目錄沒有輸入
    struct Input: Codable {}

    /// 一個供應商的設定
    struct Provider: Codable {

        /// 供應商代碼，也是偏好設定保存的字串
        var id: String

        /// 沒有指定模型時使用的模型
        var defaultModel: String

        /// 模型選單的候選模型
        var candidateModels: [String]

        /// 內建金鑰的設定名稱
        var credentialName: String
    }

    /// 整份目錄
    struct Expected: Codable {

        /// 沒有設定或代碼認不得時使用的供應商代碼
        var defaultProviderId: String

        /// 全部供應商，依選單顯示的順序
        var providers: [Provider]
    }
}

// MARK: - ParitySubjectProtocol

extension AiSummaryProviderCatalogParity: ParitySubjectProtocol {

    /// 整份目錄一個案例
    var cases: [ParityCase<Input>] {
        [ParityCase(name: "catalog", input: Input())]
    }

    /// 讀出現行 `AISummaryProvider` 的內容
    ///
    /// - Parameter input: 沒有內容的輸入
    /// - Returns: 整份目錄
    func evaluate(_ input: Input) -> Expected {
        Expected(
            defaultProviderId: AISummaryProvider.default.rawValue,
            providers: AISummaryProvider.allCases.map { provider in
                Provider(
                    id: provider.rawValue,
                    defaultModel: provider.defaultModel,
                    candidateModels: provider.candidateModels,
                    credentialName: provider.apiKeyConfigurationKey
                )
            }
        )
    }
}
