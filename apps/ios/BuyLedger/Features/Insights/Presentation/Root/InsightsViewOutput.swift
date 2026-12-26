//
//  InsightsViewOutput.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

/// 分析頁交給父層處理的輸出
enum InsightsViewOutput: Equatable, Sendable {

    /// 畫面出現或使用者要求重試，父層重新載入 App 的資料
    case refreshRequested

    /// 前往另一個畫面
    ///
    /// - Parameter destination: 要前往的目的地
    case navigate(AppDestination)
}

// MARK: - Init

extension InsightsViewOutput {

    /// 由共用模組的輸出建立
    ///
    /// - Parameter output: 共用模組的輸出
    init(_ output: any SharedPresentation.insights.InsightsOutput) {
        switch output.sealedType() {
        case .refreshRequested:
            self = .refreshRequested

        case .navigate(let navigate):
            self = .navigate(AppDestination(navigate.value.destination))
        }
    }
}
