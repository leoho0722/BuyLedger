//
//  AISummaryViewOutput.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

/// AI 摘要交給父層處理的輸出
enum AISummaryViewOutput: Equatable, Sendable {

    /// 使用者要求關閉摘要
    case closeRequested
}

// MARK: - Init

extension AISummaryViewOutput {

    /// 由共用模組的輸出建立
    ///
    /// - Parameter output: 共用模組的輸出
    init(_ output: any SharedPresentation.aisummary.AiSummaryOutput) {
        switch output.sealedType() {
        case .closeRequested:
            self = .closeRequested
        }
    }
}
