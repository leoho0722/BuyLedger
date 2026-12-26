//
//  DashboardViewOutput.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

/// 總覽頁交給父層處理的輸出
enum DashboardViewOutput: Equatable, Sendable {

    /// 前往另一個畫面
    ///
    /// - Parameter destination: 要前往的目的地
    case navigate(AppDestination)

    /// 畫面出現或使用者重試，父層要重新載入其他畫面共用的資料
    case refreshRequested
}

// MARK: - Init

extension DashboardViewOutput {

    /// 由共用模組的輸出建立
    ///
    /// - Parameter output: 共用模組的輸出
    init(_ output: any SharedPresentation.dashboard.DashboardOutput) {
        switch output.sealedType() {
        case .navigate(let navigate):
            self = .navigate(AppDestination(navigate.value.destination))

        case .refreshRequested:
            self = .refreshRequested
        }
    }
}
