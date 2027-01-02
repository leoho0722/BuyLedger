//
//  CustomersViewOutput.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

/// 客戶頁交給父層處理的輸出
enum CustomersViewOutput: Equatable, Sendable {

    /// 前往另一個畫面
    ///
    /// - Parameter destination: 要前往的目的地
    case navigate(AppDestination)
}

// MARK: - Init

extension CustomersViewOutput {

    /// 由共用模組的輸出建立
    ///
    /// - Parameter output: 共用模組的輸出
    init(_ output: any SharedPresentation.customers.CustomersOutput) {
        switch output.sealedType() {
        case .navigate(let navigate):
            self = .navigate(AppDestination(navigate.value.destination))
        }
    }
}
