//
//  AISummaryProvider.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/24.
//

/// AI 摘要可用的供應商清單
///
/// - Note: 新增供應商要補四件事：加 case、在 `AISummaryService` 建立該供應商的 chat client、
///   在後端加入相同代碼的供應商、在共用模組的 `AiSummaryProviderOption` 加相同內容的一筆
/// - Note: raw value 是 `settings.aiSummaryProvider` 的儲存格式，改 case 名稱等於改儲存格式
enum AISummaryProvider: String, CaseIterable, Sendable {

    /// Anthropic (Claude 系列模型)
    case anthropic

    // MARK: - Properties

    /// 沒有設定或設定值無法辨識時使用的供應商
    static let `default`: Self = .anthropic
}

// MARK: - Computed Properties

extension AISummaryProvider {

    /// 供應商的名稱，不翻譯
    var displayName: String {
        switch self {
        case .anthropic:
            "Anthropic"
        }
    }

    /// 從未收到後端的模型選單時使用的預設模型
    var defaultModel: String {
        switch self {
        case .anthropic:
            "claude-sonnet-5-6"
        }
    }
}
